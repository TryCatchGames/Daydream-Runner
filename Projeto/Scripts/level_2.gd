extends Node2D

signal saida_concluida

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
const MARGEM_SPAWN_FORA_DA_TELA := 180.0
const MARGEM_SPAWN_RETA_FINAL := 4.0
const MARGEM_SPAWN_DASH := 4.0
const VELOCIDADE_SAIDA := 400.0
const ACELERACAO_SAIDA := 1600.0
const AVISO_CHEGADA := "CHEGANDO À ESCOLA"

@export_group("Semáforo")
@export_range(1.0, 180.0, 1.0) var duracao_semaforo := 60.0
## Limite inicial de protótipo; o GDD ainda não fixa a população simultânea.
@export_range(1, 12, 1) var limite_inimigos := 3
@export_range(0.5, 30.0, 0.1) var intervalo_reposicao := 2.5
@export var inimigo_voador: PackedScene
@export var inimigo_esqueleto: PackedScene
@export var inimigo_diabo_voador: PackedScene
@export var coleta_tempo_extra: PackedScene
@export_range(1.0, 60.0, 1.0) var tempo_ate_coleta_de_tempo := 20.0
@export_group("Corrida")
@export_range(1.0, 60.0, 0.5, "suffix:s") var duracao_reta_final := 15.0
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
@onready var aviso: HudNotice = $Interface/Aviso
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
var indice_semaforo := 0
var repor_inimigos := false
var composicao_reposicao: Array[PackedScene] = []
var pickup_semaforo_criado := false
var em_batalha := false
var em_reta_final := false
var destino_final := 0.0
var encerrada := false
var saindo := false
var tamanho_sprite_saida := Vector2.ZERO
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	SaveManager.on_stage_started(2)
	rng.randomize()
	player.died.connect(_derrota)
	percurso.esquina_alcancada.connect(_ao_chegar_na_esquina)
	gerenciador_carros.time_until_traffic_stop = _tempo_ate_destino
	aviso.text = "IDA À ESCOLA"
	aviso.show()
	player.spawn.finished.connect(_iniciar_corrida, CONNECT_ONE_SHOT)


func _iniciar_corrida() -> void:
	if encerrada:
		return
	esteira.set_scrolling_enabled(true)
	gerenciador_carros.start_spawning()


func _physics_process(delta: float) -> void:
	if saindo:
		_processar_saida(delta)
		return
	if encerrada or not is_instance_valid(player) or player.spawn.in_progress:
		return
	player.position.x = minf(player.position.x, 1190.0)
	if em_batalha:
		_processar_semaforo(delta)
		_limpar_trafego_fora_da_tela()
	else:
		_processar_corrida(delta)
	if not encerrada:
		_atualizar_aviso()


func _tempo_ate_destino() -> float:
	var distancia: float = percurso.ate_parada()
	if em_reta_final:
		distancia = maxf(0.0, destino_final - percurso.distancia)
	return distancia / maxf(0.001, esteira.get_scroll_speed())


func _processar_corrida(delta: float) -> void:
	if em_reta_final and percurso.distancia >= destino_final:
		_concluir()
		return
	var pode_gerar := not em_reta_final or _tempo_ate_destino() > MARGEM_SPAWN_RETA_FINAL
	ate_obstaculo -= delta
	if pode_gerar and ate_obstaculo <= 0.0 and not obstaculos.is_empty():
		_criar_obstaculo()
	for item: Node2D in trafego.get_children():
		if item is Area2D:
			item.position.x -= esteira.get_scroll_speed() * delta
	_limpar_trafego_fora_da_tela()

	ate_coleta -= delta
	if pode_gerar and ate_coleta <= 0.0 and not power_ups_de_corrida.is_empty() and coletas.get_child_count() == 0:
		_criar_coleta_de_corrida()


func _processar_semaforo(delta: float) -> void:
	restante -= delta
	if restante <= 0.0:
		_finalizar_sessao_semaforo()
		return
	decorrido_no_semaforo += delta
	ate_inimigo -= delta
	if (
		repor_inimigos
		and ate_inimigo <= 0.0
		and inimigos.get_child_count() < limite_inimigos
		and not composicao_reposicao.is_empty()
	):
		_repor_inimigo()
	if (
		decorrido_no_semaforo >= tempo_ate_coleta_de_tempo
		and coleta_tempo_extra != null
	):
		_criar_coleta_de_semaforo()


func _ao_chegar_na_esquina(_esquina: Node2D, _automatica: bool) -> void:
	if encerrada or em_batalha or em_reta_final:
		return
	em_batalha = true
	indice_semaforo += 1
	gerenciador_carros.stop_spawning()
	restante = duracao_semaforo
	decorrido_no_semaforo = 0.0
	ate_inimigo = 0.0
	indice_inimigo = 0
	repor_inimigos = false
	composicao_reposicao.clear()
	esteira.set_scrolling_enabled(false)
	player.set("tem_esteira", false)
	_limpar_obstaculos_de_corrida()
	_limpar(coletas)
	_iniciar_inimigos_do_semaforo()
	aviso.show()


func _iniciar_inimigos_do_semaforo() -> void:
	match indice_semaforo:
		1:
			_criar_inimigo(inimigo_voador, _posicao_fora_da_tela(ALTURAS_INIMIGOS[0], true))
			_criar_inimigo(inimigo_esqueleto, _posicao_fora_da_tela(610.0, false))
			ate_inimigo = intervalo_reposicao
			_configurar_composicao_reposicao([inimigo_voador, inimigo_esqueleto])
		2:
			_criar_inimigo(inimigo_esqueleto, _posicao_fora_da_tela(610.0, false))
			_criar_inimigo(inimigo_voador, _posicao_fora_da_tela(ALTURAS_INIMIGOS[0], true))
			_criar_inimigo(inimigo_diabo_voador, _posicao_fora_da_tela(ALTURAS_INIMIGOS[1], false, 160.0))
			ate_inimigo = intervalo_reposicao
			_configurar_composicao_reposicao([
				inimigo_esqueleto,
				inimigo_voador,
				inimigo_diabo_voador,
			])
		_:
			_configurar_composicao_reposicao([inimigo_voador])


func _configurar_composicao_reposicao(cenas: Array[PackedScene]) -> void:
	composicao_reposicao.clear()
	for cena in cenas:
		if cena != null:
			composicao_reposicao.append(cena)
	repor_inimigos = not composicao_reposicao.is_empty()


func _criar_inimigo(cena: PackedScene, posicao: Vector2) -> void:
	if cena == null:
		return
	var novo := cena.instantiate() as Node2D
	if novo == null:
		push_error("A cena de inimigo do semáforo precisa ter raiz Node2D.")
		return
	novo.position = posicao
	inimigos.add_child(novo)
	indice_inimigo += 1


func _posicao_fora_da_tela(altura: float, lado_direito: bool, margem_extra: float = 0.0) -> Vector2:
	var margem := MARGEM_SPAWN_FORA_DA_TELA + maxf(margem_extra, 0.0)
	var largura_tela := get_viewport_rect().size.x
	return Vector2(largura_tela + margem if lado_direito else -margem, altura)


func _limpar_obstaculos_de_corrida() -> void:
	for item in trafego.get_children():
		if item.is_in_group("car_platform"):
			continue
		item.queue_free()


func _limpar_trafego_fora_da_tela() -> void:
	for item in trafego.get_children():
		if item is Node2D and item.global_position.x < -300.0 and gerenciador_carros.can_remove_offscreen(item):
			item.queue_free()


func _finalizar_sessao_semaforo() -> void:
	_limpar(inimigos)
	_limpar(coletas)
	repor_inimigos = false
	composicao_reposicao.clear()
	pickup_semaforo_criado = false
	if indice_semaforo >= percurso.paradas.size():
		em_reta_final = true
		destino_final = percurso.distancia + duracao_reta_final * esteira.CAR_SPEED
		gerenciador_carros.require_cars_to_clear_before_stop = true
	em_batalha = false
	esteira.set_scrolling_enabled(true)
	player.set("tem_esteira", true)
	gerenciador_carros.start_spawning()
	ate_obstaculo = rng.randf_range(
		minf(intervalo_obstaculos_min, intervalo_obstaculos_max),
		maxf(intervalo_obstaculos_min, intervalo_obstaculos_max)
	)
	ate_coleta = rng.randf_range(
		minf(intervalo_coletas_min, intervalo_coletas_max),
		maxf(intervalo_coletas_min, intervalo_coletas_max)
	)


func _criar_obstaculo() -> void:
	var cena: PackedScene = obstaculos[indice_obstaculo % obstaculos.size()]
	if cena != null:
		var item := cena.instantiate() as Node2D
		if item is Area2D:
			item.position = Vector2(1480.0, 598.0)
			if not gerenciador_carros.can_spawn_road_hazard(item, esteira.get_scroll_speed()):
				item.free()
				ate_obstaculo = 0.2
				return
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
	var cena := Trecho.sortear_coleta(power_ups_de_corrida, rng)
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
	if composicao_reposicao.is_empty():
		repor_inimigos = false
		return
	var cena := Trecho.sortear_cena(composicao_reposicao, rng)
	if cena == null:
		return
	_criar_inimigo(cena, _posicao_de_reposicao(cena))
	ate_inimigo = intervalo_reposicao


func _posicao_de_reposicao(cena: PackedScene) -> Vector2:
	var lado_direito := indice_inimigo % 2 == 0
	if cena == inimigo_voador:
		return _posicao_fora_da_tela(ALTURAS_INIMIGOS[indice_inimigo % ALTURAS_INIMIGOS.size()], lado_direito)
	if cena == inimigo_esqueleto:
		return _posicao_fora_da_tela(610.0, lado_direito)
	return _posicao_fora_da_tela(ALTURAS_INIMIGOS[1], lado_direito)


func _criar_coleta_de_semaforo() -> void:
	if pickup_semaforo_criado or not em_batalha or encerrada or player.spawn.in_progress or restante <= 0.0:
		return
	pickup_semaforo_criado = true
	var oferecer_dash := not em_reta_final and restante > MARGEM_SPAWN_DASH
	var cena := Trecho.sortear_coleta([coleta_tempo_extra], rng, oferecer_dash)
	if cena == null:
		return
	var item := cena.instantiate() as Area2D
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
		aviso.report("SEMÁFORO   %02d:%02d   ELIMINE O MÁXIMO" % [
			segundos / 60,
			segundos % 60,
		], segundos)
	elif em_reta_final:
		aviso.report(AVISO_CHEGADA)
	else:
		aviso.report("IDA À ESCOLA")


func _concluir() -> void:
	if encerrada:
		return
	encerrada = true
	sobrevivencia.desativar()
	gerenciador_carros.stop_spawning()
	var vitoria := score.finish_victory(player.took_damage)
	get_node("/root/SaveManager").complete_stage(FASE, vitoria.final_score)
	_iniciar_saida()
	player.get_node("PowerUps").clear_effects()
	_limpar(trafego)
	_limpar(inimigos)
	_limpar(coletas)
	_desacelerar_esteira()
	aviso.report(AVISO_CHEGADA)
	await saida_concluida
	aviso.hide()
	$HUD.hide()
	var resultados := RESULTADOS.instantiate()
	add_child(resultados)
	resultados.replay_requested.connect(_reiniciar)
	resultados.continue_requested.connect(_continuar)
	var partida := Leaderboard.Run.from_victory(RANKING_ID, vitoria)
	resultados.present(partida, FASE, "Ida à escola", true)


# A Fase 2 usa o controlador da kunai. A cena conduz a saída sobre o piso.
func _iniciar_saida() -> void:
	saindo = true
	player.set_physics_process(false)
	player.can_move = false
	player.tem_esteira = false
	player.finish_dash()
	player.attacking = false
	player.disable_sword_hitbox()
	player.collision_layer = 0
	var sprite: AnimatedSprite2D = player.animated_sprite
	sprite.flip_h = false
	for quadro in sprite.sprite_frames.get_frame_count(&"Running"):
		var textura := sprite.sprite_frames.get_frame_texture(&"Running", quadro)
		if textura != null:
			tamanho_sprite_saida = tamanho_sprite_saida.max(textura.get_size())


func _processar_saida(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity += player.get_gravity() * delta
	var alvo := VELOCIDADE_SAIDA if player.is_on_floor() else 0.0
	player.velocity.x = move_toward(player.velocity.x, alvo, ACELERACAO_SAIDA * delta)
	player.move_and_slide()

	var sprite: AnimatedSprite2D = player.animated_sprite
	if not player.is_on_floor():
		sprite.play(&"Jump" if player.velocity.y < 0.0 else &"Fall")
		return
	sprite.play(&"Running")
	var origem := sprite.offset
	if sprite.centered:
		origem -= tamanho_sprite_saida * 0.5
	var limites := sprite.get_global_transform_with_canvas() * Rect2(origem, tamanho_sprite_saida)
	if limites.position.x >= get_viewport_rect().end.x:
		saindo = false
		saida_concluida.emit()


func _desacelerar_esteira() -> void:
	var velocidade: float = esteira.CAR_SPEED
	var parada := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	parada.tween_property(esteira, "CAR_SPEED", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await parada.finished
	esteira.set_scrolling_enabled(false)
	esteira.CAR_SPEED = velocidade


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
	aviso.hide()
	$HUD/GameOver.present(score, true)


func _reiniciar() -> void:
	get_tree().reload_current_scene()


func _continuar() -> void:
	var destino := MENU
	if not proxima_fase.is_empty() and ResourceLoader.exists(proxima_fase):
		destino = proxima_fase
	PhaseTransition.begin(get_tree(), FASE, FASE + 1, destino)


func _limpar(grupo: Node) -> void:
	for item in grupo.get_children():
		item.queue_free()
