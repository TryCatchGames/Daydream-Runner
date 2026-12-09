extends Node2D

const Sobrevivencia := preload("res://Scripts/offscreen_survival.gd")
const Trecho := preload("res://Scripts/trecho_volta.gd")
const Leaderboard := preload("res://Scripts/leaderboard.gd")
const CarSpawnManagerScript := preload("res://Scripts/car_spawn_manager.gd")
const RESULTADOS := preload("res://Scenes/Menus/leaderboard_results.tscn")
const MENU := "res://Scenes/Menus/menu_principal.tscn"
const FASE := 4
const RANKING_ID := "level_4"
const PONTOS_COLETA := [Vector2(870, 442), Vector2(325, 530), Vector2(640, 386)]
const ALTURAS_INIMIGOS := [450, 350, 510, 405]

@export_group("Percurso")
@export var saida_da_escola: Trecho
@export var avenida_comercial: Trecho
@export var bairro_residencial: Trecho
@export var rua_de_casa: Trecho
@export_group("Destino")
## A Fase 5 da campanha usa o encontro provisório da janela de casa.
@export_file("*.tscn") var proxima_fase := "res://Scenes/Fases/Level_5.tscn"
@export_range(100.0, 800.0, 10.0) var velocidade_corrida_final := 400.0

@export_group("Janela do carro")
@export var sobrevivencia: Sobrevivencia

@onready var esteira := $Esteira
@onready var player := $Player
@onready var aviso: HudNotice = $Interface/Aviso
@onready var popup_shuriken: Control = $Interface/ShurikenPopup
@onready var percurso := $Esteira/Percurso
@onready var casa := $Esteira/EventosVisuais/Casa
@onready var trafego := $Trafego
@onready var gerenciador_carros: CarSpawnManagerScript = $CarSpawnManager
@onready var inimigos := $Inimigos
@onready var coletas := $Coletas
@onready var score: ScoreSystem = $HUD/ScoreSystem
@onready var trechos: Array[Trecho] = [saida_da_escola, avenida_comercial, bairro_residencial, rua_de_casa]

var indice := 0
var trecho: Trecho
var restante := 0.0
var em_batalha := false
var encerrada := false
var ate_obstaculo := 0.0
var ate_inimigo := 0.0
var ate_coleta := 0.0
var obstaculo := 0
var inimigo := 0
var coleta := 0
var ciclos_concluidos := 0
var parada_automatica := false
var esquina_atual: Node2D
var popup_shuriken_aberto := false

var duracao_corrida := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	SaveManager.on_stage_started(4)
	player.died.connect(_derrota)
	percurso.esquina_alcancada.connect(_ao_chegar_na_esquina)
	gerenciador_carros.time_until_traffic_stop = _tempo_ate_destino
	casa.position.x = percurso.linha_de_parada + percurso.ultima_parada + rua_de_casa.corrida * esteira.CAR_SPEED
	esteira.set_scrolling_enabled(false)
	player.set_physics_process(false)
	popup_shuriken_aberto = true
	popup_shuriken.connect("dismissed", _ao_fechar_popup_shuriken)
	player.spawn.finished.connect(_tentar_iniciar_corrida, CONNECT_ONE_SHOT)
	var linhas_controle: Array[Dictionary] = [
		{"label": "LANÇAR • TECLADO / MOUSE", "keys": ["Q", "BOTÃO DIREITO"]},
		{"label": "MIRAR • TECLADO / MOUSE", "keys": ["CURSOR"]},
		{"label": "LANÇAR • CONTROLE", "keys": ["RT / R2"]},
		{"label": "MIRAR • CONTROLE", "keys": ["ANALÓGICO DIREITO"]},
	]
	popup_shuriken.call(
		"open_popup",
		"SHURIKEN DESBLOQUEADA",
		"Você tem quatro shurikens. Elas recarregam uma de cada vez; a próxima só começa depois que a anterior termina.",
		linhas_controle,
		false
	)

func _iniciar_corrida() -> void:
	for item in coletas.get_children():
		if item.scene_file_path == Trecho.OFFENSIVE_DASH.resource_path:
			item.queue_free()
	indice = 3 if ciclos_concluidos == percurso.ciclos else mini(ciclos_concluidos, 2)
	trecho = trechos[indice]
	em_batalha = false
	duracao_corrida = _tempo_ate_destino()
	restante = duracao_corrida
	esteira.set_scrolling_enabled(true)
	player.tem_esteira = true
	obstaculo = 0
	ate_obstaculo = 1.4
	ate_coleta = minf(6.0, trecho.intervalo_coleta)
	coleta = 0
	_atualizar_aviso()
	gerenciador_carros.start_spawning()

func _ao_chegar_na_esquina(esquina: Node2D, automatica: bool) -> void:
	esquina_atual = esquina
	parada_automatica = automatica
	if indice == 3:
		trecho = bairro_residencial
	em_batalha = true
	gerenciador_carros.stop_spawning()
	restante = trecho.batalha
	esteira.set_scrolling_enabled(false)
	player.tem_esteira = false
	ate_inimigo = 0.0
	inimigo = 0
	ate_coleta = 3.5
	_limpar(coletas)
	_atualizar_aviso()

func _physics_process(delta: float) -> void:
	if encerrada or trecho == null:
		return
	player.position.x = minf(player.position.x, 1190)
	if em_batalha:
		restante -= delta
	else:
		restante = _tempo_ate_destino()
	if restante <= 0.00001:
		if em_batalha:
			if parada_automatica:
				ciclos_concluidos += 1
			_iniciar_corrida()
		else:
			_concluir()
		return

	if em_batalha:
		ate_inimigo -= delta
		if ate_inimigo <= 0 and inimigos.get_child_count() < trecho.limite and not trecho.inimigos.is_empty():
			_repor_inimigo()
	else:
		ate_obstaculo -= delta
		if ate_obstaculo <= 0 and restante > 4 and not trecho.obstaculos.is_empty():
			_criar_obstaculo()
		for sobrevivente: Node2D in inimigos.get_children():
			sobrevivente.position.x -= esteira.get_scroll_speed() * delta
			if sobrevivente.position.x < -130:
				if not sobrevivente.has_method("is_dying") or not sobrevivente.call("is_dying"):
					sobrevivente.queue_free()

	for item: Node2D in trafego.get_children():
		if item is Area2D:
			item.position.x -= esteira.get_scroll_speed() * delta
		if item.position.x < -300 and gerenciador_carros.can_remove_offscreen(item):
			item.queue_free()
	ate_coleta -= delta
	if ate_coleta <= 0 and restante > 4 and not trecho.coletas.is_empty():
		_criar_coleta()
	_atualizar_aviso()

func _ao_fechar_popup_shuriken() -> void:
	if not popup_shuriken_aberto or encerrada:
		return
	popup_shuriken_aberto = false
	_tentar_iniciar_corrida()

func _tentar_iniciar_corrida() -> void:
	if encerrada or popup_shuriken_aberto or player.spawn.in_progress or trecho != null:
		return
	player.set_physics_process(true)
	_iniciar_corrida()

func _tempo_ate_destino() -> float:
	var ate_casa: float = casa.global_position.x - percurso.linha_de_parada
	return minf(ate_casa, percurso.ate_parada()) / maxf(0.001, esteira.CAR_SPEED)

func _criar_obstaculo() -> void:
	var cena := trecho.obstaculos[obstaculo % trecho.obstaculos.size()]
	if cena != null:
		var item := cena.instantiate() as Node2D
		if item is Area2D:
			item.position = Vector2(1480, 598)
			if not gerenciador_carros.can_spawn_road_hazard(item, esteira.get_scroll_speed()):
				item.free()
				ate_obstaculo = 0.2
				return
			item.body_entered.connect(_tocar_obstaculo.bind(item))
		else:
			item.position = Vector2(1480, 497)
		trafego.add_child(item)
	ate_obstaculo = 3.0 if trecho.intervalos.is_empty() else maxf(0.8, trecho.intervalos[obstaculo % trecho.intervalos.size()])
	obstaculo += 1

func _tocar_obstaculo(body: Node2D, item: Area2D) -> void:
	if body == player and not encerrada:
		item.set_deferred("monitoring", false)
		player.take_damage(1, item)

func _repor_inimigo() -> void:
	ate_inimigo = trecho.reposicao
	var cena := Trecho.sortear_cena(trecho.inimigos, rng)
	if cena == null:
		return
	var novo := cena.instantiate() as Node2D
	# A primeira entrada vem da borda mais distante; as seguintes alternam.
	var direita: bool = (player.position.x < 640) if inimigo == 0 else inimigo % 2 == 0
	var altura: float = ALTURAS_INIMIGOS[inimigo % ALTURAS_INIMIGOS.size()]
	if novo.has_method("is_ground_enemy") and bool(novo.call("is_ground_enemy")):
		altura = player.global_position.y
	novo.position = Vector2(1340 if direita else -65, altura)
	inimigos.add_child(novo)
	inimigo += 1

func _criar_coleta() -> void:
	if encerrada or player.spawn.in_progress or restante <= 4.0:
		return
	ate_coleta = trecho.intervalo_coleta
	var oferecer_dash := em_batalha and indice < trechos.size() - 1
	var cena := Trecho.sortear_coleta(trecho.coletas, rng, oferecer_dash)
	if cena == null:
		return
	# Só uma oferta pendente na arena. O próximo item ocupa outro ponto.
	_limpar(coletas)
	var item := cena.instantiate() as Area2D
	var ponto: Vector2 = PONTOS_COLETA[coleta % PONTOS_COLETA.size()]
	item.position = ponto if em_batalha else Vector2(1350, ponto.y)
	item.scroll_speed = esteira.CAR_SPEED
	coletas.add_child(item)
	coleta += 1

func _atualizar_aviso() -> void:
	aviso.visible = em_batalha or restante > duracao_corrida - 3 or restante <= 3
	if em_batalha:
		var segundos := ceili(restante)
		var minutos := int(segundos / 60.0)
		aviso.report("SEMÁFORO %d   %02d:%02d" % [percurso.paradas.find(esquina_atual) + 1, minutos, segundos % 60], segundos)
	elif indice == trechos.size() - 1:
		aviso.report("CHEGANDO EM CASA")
	elif restante <= 3:
		aviso.report("SEMÁFORO À FRENTE")
	else:
		aviso.report(["A VOLTA PARA CASA", "AVENIDA COMERCIAL", "BAIRRO RESIDENCIAL"][indice])

func _limpar(grupo: Node) -> void:
	for item in grupo.get_children():
		item.queue_free()

func _derrota() -> void:
	if encerrada:
		return
	encerrada = true
	score.finish()
	gerenciador_carros.stop_spawning()
	esteira.set_scrolling_enabled(false)
	_limpar(trafego)
	_limpar(inimigos)
	_limpar(coletas)
	aviso.hide()
	popup_shuriken.hide()
	$HUD/GameOver.present(score, true)

func _reiniciar() -> void:
	get_tree().reload_current_scene()

func _concluir() -> void:
	if encerrada:
		return
	encerrada = true
	if sobrevivencia != null:
		sobrevivencia.desativar()
	gerenciador_carros.stop_spawning()
	var vitoria := score.finish_victory(player.took_damage)
	get_node("/root/SaveManager").complete_stage(FASE, vitoria.final_score)
	player.start_exit_run(velocidade_corrida_final)
	player.get_node("PowerUps").clear_effects()
	_limpar(inimigos)
	_limpar(trafego)
	_limpar(coletas)
	_desacelerar_esteira()
	aviso.show()
	aviso.report("CHEGANDO EM CASA")
	await player.left_screen_after_finish
	aviso.hide()
	$HUD.hide()
	var resultados := RESULTADOS.instantiate()
	add_child(resultados)
	resultados.replay_requested.connect(_reiniciar)
	resultados.continue_requested.connect(_continuar)
	var partida := Leaderboard.Run.from_victory(RANKING_ID, vitoria)
	var nome: String = PhaseTransition.PHASE_NAMES[FASE - 1]
	resultados.present(partida, FASE, nome, true)


func _continuar() -> void:
	if proxima_fase.is_empty() or not ResourceLoader.exists(proxima_fase):
		get_tree().change_scene_to_file(MENU)
		return
	PhaseTransition.begin(get_tree(), FASE, FASE + 1, proxima_fase)


func _desacelerar_esteira() -> void:
	if esteira.get_scroll_speed() <= 0.0:
		return
	var velocidade: float = esteira.CAR_SPEED
	var parada := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	parada.tween_property(esteira, "CAR_SPEED", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await parada.finished
	esteira.set_scrolling_enabled(false)
	esteira.CAR_SPEED = velocidade
