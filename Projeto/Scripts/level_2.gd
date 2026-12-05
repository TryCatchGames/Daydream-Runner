extends Node2D

const Trecho := preload("res://Scripts/trecho_volta.gd")

const Leaderboard := preload("res://Scripts/leaderboard.gd")
const CarSpawnManagerScript := preload("res://Scripts/car_spawn_manager.gd")
const Sobrevivencia := preload("res://Scripts/offscreen_survival.gd")
const RESULTADOS := preload("res://Scenes/Menus/leaderboard_results.tscn")
const MENU := "res://Scenes/Menus/menu_principal.tscn"
const FASE_3 := "res://Scenes/Fases/Level_3.tscn"
const FASE := 2
const RANKING_ID := "level_2"
const ALTURAS_INIMIGOS := [450.0, 350.0, 510.0, 405.0]
const POSICOES_COLETA := [Vector2(900, 442), Vector2(540, 520), Vector2(700, 390)]

@export_group("Semáforo")
@export_range(1.0, 180.0, 1.0) var duracao_semaforo := 60.0
## Limite inicial de protótipo; o GDD ainda não fixa a população simultânea.
@export_range(1, 12, 1) var limite_inimigos := 3
@export_range(0.5, 30.0, 0.1) var intervalo_reposicao := 2.5
@export var inimigo_voador: PackedScene
@export var coleta_tempo_extra: PackedScene
@export_range(1.0, 60.0, 1.0) var tempo_ate_coleta_de_tempo := 20.0
@export_group("Corrida")
@export var obstaculos: Array[PackedScene] = []
@export var power_ups_de_corrida: Array[PackedScene] = []
@export_range(0.5, 20.0, 0.5) var intervalo_obstaculos_min := 2.6
@export_range(0.5, 20.0, 0.5) var intervalo_obstaculos_max := 4.0
@export_range(1.0, 60.0, 0.5) var intervalo_coletas_min := 8.0
@export_range(1.0, 60.0, 0.5) var intervalo_coletas_max := 14.0
@export_group("Destino")
## Destino da transição após os resultados da ida à escola.
@export_file("*.tscn") var proxima_fase := FASE_3

@onready var esteira := $Esteira
@onready var percurso := $Esteira/Percurso
@onready var player = $Player
@onready var aviso: Label = $Interface/Aviso
@onready var reiniciar: Button = $Interface/Reiniciar
@onready var score: ScoreSystem = $HUD/ScoreSystem
@onready var trafego: Node2D = $Trafego
@onready var gerenciador_carros: CarSpawnManagerScript = $CarSpawnManager
@onready var inimigos: Node2D = $Inimigos
@onready var coletas: Node2D = $Coletas
@onready var sobrevivencia: Sobrevivencia = $SobrevivenciaForaDaTela

var restante := 0.0
var decorrido_no_semaforo := 0.0
var ate_obstaculo := 2.0
var ate_coleta := 7.0
var ate_inimigo := 0.0
var indice_obstaculo := 0
var indice_inimigo := 0
var pickup_tempo_criado := false
var em_batalha := false
var encerrada := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	SaveManager.on_stage_started(2)
	rng.randomize()
	player.died.connect(_derrota)
	reiniciar.pressed.connect(_reiniciar)
	percurso.esquina_alcancada.connect(_ao_chegar_na_esquina)
	aviso.text = "IDA À ESCOLA"
	aviso.show()


func _physics_process(delta: float) -> void:
	if encerrada or not is_instance_valid(player):
		return
	player.position.x = minf(player.position.x, 1190.0)
	if em_batalha:
		_processar_semaforo(delta)
	else:
		_processar_corrida(delta)
	if not encerrada:
		_atualizar_aviso()


func _processar_corrida(delta: float) -> void:
	ate_obstaculo -= delta
	if ate_obstaculo <= 0.0 and not obstaculos.is_empty():
		_criar_obstaculo()
	for item: Node2D in trafego.get_children():
		if item is Area2D:
			item.position.x -= esteira.get_scroll_speed() * delta
		if item.global_position.x < -300.0:
			item.queue_free()

	ate_coleta -= delta
	if ate_coleta <= 0.0 and not power_ups_de_corrida.is_empty() and coletas.get_child_count() == 0:
		_criar_coleta_de_corrida()


func _processar_semaforo(delta: float) -> void:
	restante -= delta
	decorrido_no_semaforo += delta
	ate_inimigo -= delta
	if (
		ate_inimigo <= 0.0
		and inimigos.get_child_count() < limite_inimigos
		and inimigo_voador != null
	):
		_repor_inimigo()
	if (
		not pickup_tempo_criado
		and decorrido_no_semaforo >= tempo_ate_coleta_de_tempo
		and coleta_tempo_extra != null
	):
		_criar_coleta_de_tempo()
	if restante <= 0.0:
		_concluir()
		return


func _ao_chegar_na_esquina(_esquina: Node2D, _automatica: bool) -> void:
	if encerrada or em_batalha:
		return
	em_batalha = true
	gerenciador_carros.stop_spawning()
	restante = duracao_semaforo
	decorrido_no_semaforo = 0.0
	ate_inimigo = 0.0
	indice_inimigo = 0
	esteira.set_scrolling_enabled(false)
	player.set("tem_esteira", false)
	_limpar(trafego)
	_limpar(coletas)
	aviso.show()


func _criar_obstaculo() -> void:
	var cena: PackedScene = obstaculos[indice_obstaculo % obstaculos.size()]
	if cena != null:
		var item := cena.instantiate() as Node2D
		if item is Area2D:
			item.position = Vector2(1480.0, 598.0)
			item.body_entered.connect(_tocar_obstaculo.bind(item))
		else:
			item.position = Vector2(1480.0, 497.0)
		trafego.add_child(item)
	indice_obstaculo += 1
	ate_obstaculo = rng.randf_range(
		minf(intervalo_obstaculos_min, intervalo_obstaculos_max),
		maxf(intervalo_obstaculos_min, intervalo_obstaculos_max)
	)


func _tocar_obstaculo(body: Node2D, item: Area2D) -> void:
	if body == player and not encerrada:
		item.set_deferred("monitoring", false)
		player.take_damage(1, item)


func _criar_coleta_de_corrida() -> void:
	var cena := Trecho.sortear_cena(power_ups_de_corrida, rng)
	var ponto: Vector2 = POSICOES_COLETA[rng.randi_range(0, POSICOES_COLETA.size() - 1)]
	ate_coleta = rng.randf_range(
		minf(intervalo_coletas_min, intervalo_coletas_max),
		maxf(intervalo_coletas_min, intervalo_coletas_max)
	)
	if cena == null:
		return
	var item := cena.instantiate() as Area2D
	item.position = Vector2(1480.0, ponto.y)
	item.set("scroll_speed", float(esteira.get("CAR_SPEED")))
	coletas.add_child(item)


func _repor_inimigo() -> void:
	var novo := inimigo_voador.instantiate() as Node2D
	var lado_direito: bool = (player.position.x < 640.0) if indice_inimigo == 0 else (indice_inimigo % 2 == 0)
	novo.position = Vector2(
		1340.0 if lado_direito else -65.0,
		ALTURAS_INIMIGOS[indice_inimigo % ALTURAS_INIMIGOS.size()]
	)
	inimigos.add_child(novo)
	indice_inimigo += 1
	ate_inimigo = intervalo_reposicao


func _criar_coleta_de_tempo() -> void:
	pickup_tempo_criado = true
	var item := coleta_tempo_extra.instantiate() as Area2D
	item.position = Vector2(640.0, 500.0)
	item.set("scroll_speed", 0.0)
	coletas.add_child(item)


func can_collect_extra_time() -> bool:
	return em_batalha and not encerrada


func add_battle_time(seconds: float) -> void:
	if not can_collect_extra_time():
		return
	restante += maxf(seconds, 0.0)
	_atualizar_aviso()


func _atualizar_aviso() -> void:
	if em_batalha:
		var segundos := ceili(maxf(restante, 0.0))
		aviso.text = "SEMÁFORO   %02d:%02d   ELIMINE O MÁXIMO" % [
			segundos / 60,
			segundos % 60,
		]
	elif not encerrada:
		aviso.text = "IDA À ESCOLA"


func _concluir() -> void:
	if encerrada:
		return
	encerrada = true
	sobrevivencia.desativar()
	gerenciador_carros.stop_spawning()
	var vitoria := score.finish_victory(player.took_damage)
	get_node("/root/SaveManager").complete_stage(FASE, vitoria.final_score)
	esteira.set_scrolling_enabled(false)
	player.set("tem_esteira", false)
	player.set("can_move", false)
	player.collision_layer = 0
	player.get_node("PowerUps").clear_effects()
	_limpar(trafego)
	_limpar(inimigos)
	_limpar(coletas)
	aviso.text = "FASE CONCLUÍDA"
	await get_tree().create_timer(1.0, false).timeout
	$HUD.hide()
	var resultados := RESULTADOS.instantiate()
	add_child(resultados)
	resultados.replay_requested.connect(_reiniciar)
	resultados.continue_requested.connect(_continuar)
	var partida := Leaderboard.Run.from_victory(RANKING_ID, vitoria)
	resultados.present(partida, FASE, "Ida à escola", true)


func _derrota() -> void:
	if encerrada:
		return
	encerrada = true
	gerenciador_carros.stop_spawning()
	score.finish()
	esteira.set_scrolling_enabled(false)
	_limpar(trafego)
	_limpar(inimigos)
	_limpar(coletas)
	aviso.text = "FIM DA CORRIDA   %05d" % score.get_score()
	reiniciar.show()
	reiniciar.grab_focus()


func _reiniciar() -> void:
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if reiniciar.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(MENU)


func _continuar() -> void:
	var destino := MENU
	if not proxima_fase.is_empty() and ResourceLoader.exists(proxima_fase):
		destino = proxima_fase
	PhaseTransition.begin(get_tree(), FASE, FASE + 1, destino)


func _limpar(grupo: Node) -> void:
	for item in grupo.get_children():
		item.queue_free()
