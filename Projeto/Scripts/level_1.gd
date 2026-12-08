extends Node2D
## Orquestra a corrida e o combate do tutorial sem duplicar os sistemas de fase.

const Trecho := preload("res://Scripts/trecho_volta.gd")
const Leaderboard := preload("res://Scripts/leaderboard.gd")
const CarSpawnManagerScript := preload("res://Scripts/car_spawn_manager.gd")
const Sobrevivencia := preload("res://Scripts/offscreen_survival.gd")
const Percurso := preload("res://Scripts/percurso_esquinas.gd")
const Conveyor := preload("res://Scripts/esteira.gd")
const RESULTADOS := preload("res://Scenes/Menus/leaderboard_results.tscn")
const TRANSICAO := preload("res://Scripts/transicao_fase.gd")
const FASE_2 := "res://Scenes/Fases/Level_2.tscn"
const ID_RANKING := "level_1"
const ALTURAS_INIMIGOS := [450.0, 350.0, 510.0, 405.0]
const PONTOS_COLETAS := [Vector2(870, 442), Vector2(325, 530), Vector2(640, 386)]

signal ranking_popup_dismissed

@export_group("Corrida")
@export_range(200.0, 700.0, 10.0, "suffix:px/s") var velocidade_cenario := 360.0
@export_range(200.0, 900.0, 10.0, "suffix:px/s") var velocidade_carros := 560.0
@export_range(12.0, 120.0, 1.0, "suffix:s") var corrida_ate_semaforo_1 := 20.0
@export_range(1.0, 20.0, 0.5, "suffix:s") var intervalo_obstaculos_min := 5.0
@export_range(1.0, 20.0, 0.5, "suffix:s") var intervalo_obstaculos_max := 7.5
@export var obstaculos: Array[PackedScene] = []
@export var power_ups_corrida: Array[PackedScene] = []
@export_range(1.0, 60.0, 0.5, "suffix:s") var intervalo_coletas_min := 9.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var intervalo_coletas_max := 14.0

@export_group("Semáforo")
@export var semaforo_1: Trecho
@export var coleta_tempo_extra: PackedScene
@export_range(1.0, 60.0, 1.0, "suffix:s") var tempo_ate_coleta_tempo := 20.0

@export_group("Conclusão")
@export_range(1.0, 20.0, 0.5, "suffix:s") var corrida_final := 5.0
@export_range(200.0, 800.0, 10.0, "suffix:px/s") var velocidade_corrida_final := 400.0
@export_file("*.tscn") var proxima_fase := FASE_2

@onready var esteira: Conveyor = $Esteira
@onready var percurso: Percurso = $Esteira/Percurso
@onready var player: CharacterBody2D = $Player
@onready var tutorial: Node = $TutorialManager
@onready var label_tutorial: Label = $CanvasLayer/LabelTutorial
@onready var popup_tutorial_batalha: Control = $Interface/TutorialBatalhaPopup
@onready var popup_ranking: Control = $Interface/RankingPopup
@onready var aviso: Label = $Interface/Aviso
@onready var reiniciar: Button = $Interface/Reiniciar
@onready var score: ScoreSystem = $HUD/ScoreSystem
@onready var trafego: Node2D = $Trafego
@onready var carros_tutorial: Node2D = $Carros
@onready var gerenciador_carros: CarSpawnManagerScript = $CarSpawnManager
@onready var inimigos: Node2D = $Inimigos
@onready var coletas: Node2D = $Coletas
@onready var sobrevivencia: Sobrevivencia = $SobrevivenciaForaDaTela

var _rng := RandomNumberGenerator.new()
var _tutorial_movimento_concluido := false
var _parada_pendente: Node2D
var _paradas_iniciadas := 0
var _trecho_atual: Trecho
var _em_batalha := false
var _batalha_ativa := false
var _aguardando_tutorial_combate := false
var _tutorial_combate_exibido := false
var _ataque_tutorial_pendente := false
var _tempo_restante := 0.0
var _tempo_batalha_decorrido := 0.0
var _ate_inimigo := 0.0
var _ate_obstaculo := 2.0
var _ate_coleta := 6.0
var _indice_inimigo := 0
var _indice_obstaculo := 0
var _indice_coleta := 0
var _coleta_tempo_criada := false
var _corrida_final_ativa := false
var _encerrada := false


func _enter_tree() -> void:
	var percurso_config := get_node_or_null("Esteira/Percurso") as Percurso
	if percurso_config == null:
		return
	var adicionais := percurso_config.get_node_or_null("Adicionais")
	if adicionais == null:
		return
	var primeira_esquina := adicionais.get_node_or_null("EsquinaSemaforo1") as Node2D
	if primeira_esquina == null:
		return
	var linha_de_parada := float(percurso_config.get("linha_de_parada"))
	var distancia_primeiro_semaforo := velocidade_cenario * corrida_ate_semaforo_1
	primeira_esquina.position.x = linha_de_parada + distancia_primeiro_semaforo


func _ready() -> void:
	SaveManager.on_stage_started(1)
	_rng.randomize()
	popup_ranking.connect("dismissed", _on_ranking_popup_dismissed)
	player.connect("died", _derrota)
	reiniciar.pressed.connect(_reiniciar)
	percurso.esquina_alcancada.connect(_ao_chegar_na_esquina)
	tutorial.connect("movement_tutorial_completed", _ao_concluir_tutorial_movimento)
	esteira.CAR_SPEED = velocidade_cenario
	gerenciador_carros.auto_start = false
	gerenciador_carros.stop_spawning()
	gerenciador_carros.car_speed = velocidade_carros
	gerenciador_carros.spawn_container_path = NodePath("../Trafego")
	reiniciar.hide()
	aviso.hide()
	if percurso.paradas.is_empty():
		push_error("Level_1 precisa ter um semáforo configurado em Percurso.")


func _input(event: InputEvent) -> void:
	if not _aguardando_tutorial_combate:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed(&"attack"):
		_ataque_tutorial_pendente = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_ataque_tutorial_pendente = true


func _physics_process(delta: float) -> void:
	if _encerrada or not is_instance_valid(player):
		return
	player.position.x = minf(player.position.x, 1190.0)
	if not _tutorial_movimento_concluido:
		return
	if _aguardando_tutorial_combate:
		_processar_tutorial_combate()
		_atualizar_aviso()
		return
	if _em_batalha:
		_processar_batalha(delta)
	else:
		_processar_corrida(delta)
	if _corrida_final_ativa:
		var fim_do_percurso := percurso.fim
		var distancia := percurso.distancia
		if distancia >= fim_do_percurso + velocidade_corrida_final * corrida_final:
			_concluir_fase()
	if not _encerrada:
		_atualizar_aviso()


func _ao_concluir_tutorial_movimento() -> void:
	if _tutorial_movimento_concluido or _encerrada:
		return
	_tutorial_movimento_concluido = true
	gerenciador_carros.start_spawning()
	aviso.show()
	if is_instance_valid(_parada_pendente):
		_iniciar_semaforo(_parada_pendente)
		_parada_pendente = null


func _ao_chegar_na_esquina(esquina: Node2D, _automatica: bool) -> void:
	if _encerrada or _em_batalha or _paradas_iniciadas >= 1:
		return
	if not _tutorial_movimento_concluido:
		_parada_pendente = esquina
		_esteira_parar()
		return
	_iniciar_semaforo(esquina)


func _iniciar_semaforo(_esquina: Node2D) -> void:
	if _paradas_iniciadas >= 1:
		return
	_trecho_atual = semaforo_1
	if _trecho_atual == null:
		push_error("Configure o recurso do semáforo no Inspector da Level_1.")
		return
	_paradas_iniciadas += 1
	_em_batalha = true
	_batalha_ativa = false
	_esteira_parar()
	player.set("tem_esteira", false)
	gerenciador_carros.stop_spawning()
	_limpar(trafego)
	_limpar(carros_tutorial)
	_limpar(coletas)
	_limpar(inimigos)
	_indice_inimigo = 0
	_indice_coleta = 0
	_coleta_tempo_criada = false
	_tempo_batalha_decorrido = 0.0
	_ate_inimigo = 0.0
	_ate_coleta = 3.5
	if not _tutorial_combate_exibido:
		_aguardando_tutorial_combate = true
		_ataque_tutorial_pendente = false
		player.set("tutorial_horizontal_locked", true)
		popup_tutorial_batalha.show()
	else:
		_comecar_batalha()


func _processar_tutorial_combate() -> void:
	if _ataque_tutorial_pendente:
		_ataque_tutorial_pendente = false
		_aguardando_tutorial_combate = false
		popup_tutorial_batalha.hide()
		_tutorial_combate_exibido = true
		_comecar_batalha()


func _comecar_batalha() -> void:
	_batalha_ativa = true
	player.set("tutorial_horizontal_locked", false)
	_tempo_restante = maxf(_trecho_atual.batalha, 1.0)
	_tempo_batalha_decorrido = 0.0
	_ate_inimigo = 0.0
	_ate_coleta = 3.5
	_atualizar_aviso()


func _processar_batalha(delta: float) -> void:
	if not _batalha_ativa:
		return
	_tempo_restante -= delta
	_tempo_batalha_decorrido += delta
	_ate_inimigo -= delta
	if (
		_ate_inimigo <= 0.0
		and inimigos.get_child_count() < _trecho_atual.limite
		and not _trecho_atual.inimigos.is_empty()
	):
		_repor_inimigo()
	_ate_coleta -= delta
	if (
		_ate_coleta <= 0.0
		and coletas.get_child_count() == 0
		and not _trecho_atual.coletas.is_empty()
	):
		_criar_coleta_batalha()
	if (
		not _coleta_tempo_criada
		and _tempo_batalha_decorrido >= tempo_ate_coleta_tempo
		and coletas.get_child_count() == 0
		and coleta_tempo_extra != null
	):
		_criar_coleta_tempo()
	if _tempo_restante <= 0.0:
		_encerrar_batalha()


func _processar_corrida(delta: float) -> void:
	_ate_obstaculo -= delta
	if (
		_ate_obstaculo <= 0.0
		and not _corrida_final_ativa
		and not obstaculos.is_empty()
		and _tempo_ate_proxima_parada() > 4.0
	):
		_criar_obstaculo()
	for item: Node in trafego.get_children():
		if item is Area2D:
			item.position.x -= esteira.get_scroll_speed() * delta
			if item.position.x < -300.0:
				item.queue_free()
	_ate_coleta -= delta
	if (
		_ate_coleta <= 0.0
		and not power_ups_corrida.is_empty()
		and coletas.get_child_count() == 0
	):
		_criar_coleta_corrida()


func _tempo_ate_proxima_parada() -> float:
	var distancia := percurso.ate_parada()
	return distancia / maxf(esteira.get_scroll_speed(), 0.001)


func _criar_obstaculo() -> void:
	var cena: PackedScene = obstaculos[_indice_obstaculo % obstaculos.size()]
	_indice_obstaculo += 1
	_ate_obstaculo = _rng.randf_range(
		minf(intervalo_obstaculos_min, intervalo_obstaculos_max),
		maxf(intervalo_obstaculos_min, intervalo_obstaculos_max)
	)
	if cena == null:
		return
	var item := cena.instantiate() as Area2D
	if item == null:
		return
	item.position = Vector2(1480.0, 598.0)
	item.collision_mask = player.collision_layer
	item.body_entered.connect(_tocar_obstaculo.bind(item))
	trafego.add_child(item)


func _tocar_obstaculo(body: Node2D, item: Area2D) -> void:
	if body == player and not _encerrada:
		item.set_deferred("monitoring", false)
		player.call("take_damage", 1, item)


func _criar_coleta_corrida() -> void:
	var cena := Trecho.sortear_cena(power_ups_corrida, _rng)
	var altura: float = PONTOS_COLETAS[_rng.randi_range(0, PONTOS_COLETAS.size() - 1)].y
	_criar_coleta(cena, Vector2(1480.0, altura), esteira.CAR_SPEED)
	_ate_coleta = _rng.randf_range(
		minf(intervalo_coletas_min, intervalo_coletas_max),
		maxf(intervalo_coletas_min, intervalo_coletas_max)
	)


func _criar_coleta_batalha() -> void:
	_ate_coleta = maxf(_trecho_atual.intervalo_coleta, 2.0)
	var cena := Trecho.sortear_cena(_trecho_atual.coletas, _rng)
	if cena == null:
		return
	var ponto: Vector2 = PONTOS_COLETAS[_indice_coleta % PONTOS_COLETAS.size()]
	_indice_coleta += 1
	_criar_coleta(cena, ponto, 0.0)


func _criar_coleta_tempo() -> void:
	_coleta_tempo_criada = true
	_criar_coleta(coleta_tempo_extra, Vector2(640.0, 500.0), 0.0)


func _criar_coleta(cena: PackedScene, ponto: Vector2, velocidade: float) -> void:
	if cena == null:
		return
	var item := cena.instantiate() as Area2D
	if item == null:
		return
	item.position = ponto
	item.set("scroll_speed", velocidade)
	coletas.add_child(item)


func _repor_inimigo() -> void:
	_ate_inimigo = maxf(_trecho_atual.reposicao, 0.5)
	var cena := Trecho.sortear_cena(_trecho_atual.inimigos, _rng)
	if cena == null:
		return
	var inimigo := cena.instantiate() as Node2D
	if inimigo == null:
		return
	var entra_pela_direita := (player.position.x < 640.0) if _indice_inimigo == 0 else _indice_inimigo % 2 == 0
	var altura: float = ALTURAS_INIMIGOS[_indice_inimigo % ALTURAS_INIMIGOS.size()]
	if inimigo.has_method("is_ground_enemy") and bool(inimigo.call("is_ground_enemy")):
		altura = player.global_position.y
	inimigo.position = Vector2(
		1340.0 if entra_pela_direita else -65.0,
		altura
	)
	inimigos.add_child(inimigo)
	_indice_inimigo += 1


func _encerrar_batalha() -> void:
	_batalha_ativa = false
	_em_batalha = false
	_limpar(inimigos)
	_limpar(coletas)
	if _paradas_iniciadas >= 1:
		_corrida_final_ativa = true
		esteira.CAR_SPEED = velocidade_corrida_final
	else:
		_ate_obstaculo = 4.0
		_ate_coleta = 6.0
	player.set("tem_esteira", true)
	esteira.set_scrolling_enabled(true)
	gerenciador_carros.start_spawning()
	_atualizar_aviso()


func can_collect_extra_time() -> bool:
	return _em_batalha and _batalha_ativa and not _encerrada


func add_battle_time(seconds: float) -> void:
	if not can_collect_extra_time():
		return
	_tempo_restante += maxf(seconds, 0.0)
	_atualizar_aviso()


func _atualizar_aviso() -> void:
	if _aguardando_tutorial_combate:
		aviso.text = "SEMÁFORO %d  •  TUTORIAL DE BATALHA" % _paradas_iniciadas
	elif _em_batalha:
		var segundos := ceili(maxf(_tempo_restante, 0.0))
		var minutos := int(segundos / 60.0)
		aviso.text = "SEMÁFORO %d   %02d:%02d   DERROTE OS INIMIGOS" % [
			_paradas_iniciadas,
			minutos,
			segundos % 60,
		]
	elif _corrida_final_ativa:
		aviso.text = "CORRIDA FINAL"
	else:
		var proxima_corrida := "CORRIDA I" if _paradas_iniciadas == 0 else "CORRIDA II"
		if _tempo_ate_proxima_parada() <= 3.0:
			aviso.text = "SEMÁFORO À FRENTE"
		else:
			aviso.text = proxima_corrida
	aviso.show()


func _concluir_fase() -> void:
	if _encerrada:
		return
	_encerrada = true
	sobrevivencia.desativar()
	gerenciador_carros.stop_spawning()
	var vitoria := score.finish_victory(player.took_damage)
	get_node("/root/SaveManager").complete_stage(1, vitoria.final_score)
	player.set("tem_esteira", false)
	player.set("can_move", false)
	player.get_node("PowerUps").clear_effects()
	_limpar(trafego)
	_limpar(carros_tutorial)
	_limpar(inimigos)
	_limpar(coletas)
	aviso.text = "FASE CONCLUÍDA   %05d" % vitoria.base_score
	await _desacelerar_esteira()
	await get_tree().create_timer(0.8).timeout
	var linhas_controle: Array[Dictionary] = []
	popup_ranking.call(
		"open_popup",
		"RANKING DAS FASES",
		"Cada fase tem seu próprio Top 5. Termine esta fase sem sofrer dano em nenhum momento para receber o dobro dos pontos.",
		linhas_controle,
		true
	)
	await ranking_popup_dismissed
	$HUD.hide()
	var tela := RESULTADOS.instantiate()
	add_child(tela)
	tela.replay_requested.connect(_reiniciar)
	tela.continue_requested.connect(_continuar)
	var partida := Leaderboard.Run.from_victory(ID_RANKING, vitoria)
	tela.present(partida, 1, "Tutorial", true)


func _on_ranking_popup_dismissed() -> void:
	ranking_popup_dismissed.emit()


func _derrota() -> void:
	if _encerrada:
		return
	_encerrada = true
	gerenciador_carros.stop_spawning()
	sobrevivencia.desativar()
	esteira.set_scrolling_enabled(false)
	player.set("tem_esteira", false)
	player.get_node("PowerUps").clear_effects()
	score.finish()
	_limpar(trafego)
	_limpar(carros_tutorial)
	_limpar(inimigos)
	_limpar(coletas)
	label_tutorial.hide()
	popup_tutorial_batalha.hide()
	aviso.text = "FIM DA CORRIDA   %05d" % score.get_score()
	aviso.show()
	reiniciar.show()
	reiniciar.grab_focus()


func _reiniciar() -> void:
	get_tree().reload_current_scene()


func _continuar() -> void:
	var destino := proxima_fase
	if destino.is_empty() or not ResourceLoader.exists(destino):
		destino = "res://Scenes/Menus/menu_principal.tscn"
	TRANSICAO.begin(get_tree(), 1, 2, destino)


func _desacelerar_esteira() -> void:
	var velocidade: float = esteira.CAR_SPEED
	var desaceleracao := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	desaceleracao.tween_property(esteira, "CAR_SPEED", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await desaceleracao.finished
	esteira.set_scrolling_enabled(false)
	esteira.CAR_SPEED = velocidade


func _esteira_parar() -> void:
	gerenciador_carros.stop_spawning()
	esteira.set_scrolling_enabled(false)
	player.set("tem_esteira", false)


func _limpar(grupo: Node) -> void:
	for item in grupo.get_children():
		item.queue_free()
