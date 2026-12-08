extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/fast_fall_test.gd.

const Player := preload("res://Scripts/player.gd")
const TutorialPlayer := preload("res://Scripts/playerTutorial.gd")
const Tutorial := preload("res://Scripts/tutorial.gd")
const Carro := preload("res://Scripts/carro_1.gd")
const OUTRAS_FASES := ["Tutorial", "Level_1", "Level_2", "Level_3", "Level_5", "BossFight", "FaseBatalha"]

var _fase
var _jogador: Player
var _gravidade_por_quadro: float
var _falhas := 0
var _verificacoes := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	change_scene_to_file("res://Scenes/Fases/Level_4.tscn")
	await scene_changed
	_fase = current_scene
	_jogador = _fase.player as Player
	_fase.gerenciador_carros.stop_spawning()
	_fase.ate_obstaculo = 1000.0
	_fase.ate_coleta = 1000.0
	await _quadros(65)
	_jogador.position.x = 1000.0
	_gravidade_por_quadro = _jogador.get_gravity().y / 60.0
	_conferir(_jogador.fast_fall_enabled and _jogador.is_on_floor(), "Fase 4 habilitada e jogador no chão")
	_tecla(KEY_S, true)
	await _quadros(1)
	_conferir(_jogador.is_on_floor() and _jogador.velocity.y == 0.0, "pressionar S no chão não altera o movimento vertical")
	_tecla_baixo(KEY_S, false)
	await _quadros(1)

	await _pular()
	_conferir(_jogador.velocity.y < 0.0 and _jogador.animated_sprite.animation == &"Jump",
			"salto normal antes de ativar Fast Fall")
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	var velocidade_ativacao := _jogador.velocity.y
	var aceleracao := _gravidade_por_quadro * _jogador.fast_fall_gravity_multiplier
	_conferir(is_equal_approx(velocidade_ativacao, _jogador.fast_fall_initial_speed + aceleracao)
			and _jogador.animated_sprite.animation == &"Fall", "S cancela a subida no primeiro quadro")
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, velocidade_ativacao + aceleracao),
			"S mantido acelera a queda sem repetir o impulso")
	paused = true
	var posicao_pausada := _jogador.position
	await _quadros(5)
	_conferir(_jogador.position == posicao_pausada, "pausa congela o Fast Fall")
	paused = false
	await _pular()
	_conferir(not _jogador.air_jump_available and _jogador.velocity.y < -400.0,
			"pulo duplo tem prioridade com S mantido")
	await _quadros(3)
	_conferir(_jogador.velocity.y < -350.0, "S mantido preserva a segunda subida")
	_tecla_baixo(KEY_S, false)
	await _quadros(1)
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, velocidade_ativacao),
			"seta para baixo cancela a subida do pulo duplo")
	_tecla_baixo(KEY_DOWN, false)
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, velocidade_ativacao + _gravidade_por_quadro),
			"soltar preserva a velocidade adquirida e restaura a gravidade normal")
	var velocidade_anterior := _jogador.velocity.y
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, velocidade_anterior + aceleracao),
			"reativação em descida acima do impulso só acrescenta gravidade")
	await _quadros(20)
	_conferir(_jogador.is_on_floor() and _jogador.air_jump_available and _jogador.velocity.y == 0.0
			and _jogador.health == Player.MAX_HEALTH, "pouso no chão recarrega o pulo e mantém a vida")
	await _pular()
	_conferir(_jogador.velocity.y < -400.0, "sair do chão com a seta mantida preserva a subida")
	_tecla_baixo(KEY_DOWN, false)
	await _quadros(1)
	Input.action_press("dash")
	_tecla_baixo(KEY_S, true)
	await _quadros(3)
	Input.action_release("dash")
	_conferir(_jogador.dashing and _jogador.velocity == Vector2(Player.DASH_SPEED_RIGHT, 0.0),
			"Fast Fall preserva o dash aéreo e sua velocidade")
	_tecla_baixo(KEY_S, false)
	await _quadros(60)

	await _verificar_limite()
	await _verificar_carro()
	await _verificar_fora_da_tela_e_saida()
	for nome in OUTRAS_FASES:
		await _verificar_fase(nome)
	print("FAST_FALL: %d verificações, %d falhas" % [_verificacoes, _falhas])
	quit(1 if _falhas else 0)


func _verificar_fase(nome: String) -> void:
	change_scene_to_file("res://Scenes/Fases/%s.tscn" % nome)
	await scene_changed
	var jogador := current_scene.get_node("Player") as CharacterBody2D
	var sprite := jogador.get_node("AnimatedSprite2D") as AnimatedSprite2D
	_conferir(bool(jogador.get("fast_fall_enabled"))
			and jogador.get("fast_fall_gravity_multiplier") == 2.5
			and jogador.get("fast_fall_initial_speed") == 250.0
			and jogador.get("fast_fall_max_speed") == 1200.0, "%s inicia com os ajustes padrão" % nome)

	var tutorial := current_scene as Tutorial
	if tutorial == null:
		tutorial = current_scene.get_node_or_null("TutorialManager") as Tutorial
	if tutorial != null:
		await _verificar_bloqueios_tutorial(tutorial, jogador as TutorialPlayer)
	elif nome == "FaseBatalha":
		# Começa no chão da arena, longe dos veículos estacionados.
		jogador.position.x = 570.0

	await _esperar_chao(jogador, sprite)
	jogador.position.x = maxf(jogador.position.x, 220.0)
	await _pular()
	_conferir(jogador.velocity.y < 0.0, "%s permite o salto" % nome)
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	var gravidade := jogador.get_gravity().y / 60.0
	var impulso := 250.0 + gravidade * 2.5
	_conferir(is_equal_approx(jogador.velocity.y, impulso) and sprite.animation == &"Fall",
			"%s cancela a subida no primeiro quadro" % nome)
	await _pular()
	_conferir(jogador.velocity.y < 0.0 and not bool(jogador.get("air_jump_available")),
			"%s permite o pulo duplo com S mantido" % nome)
	_tecla_baixo(KEY_S, false)
	await _quadros(1)
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(1)
	_conferir(is_equal_approx(jogador.velocity.y, impulso), "%s permite cancelar o pulo duplo" % nome)
	_tecla_baixo(KEY_DOWN, false)
	await _quadros(1)
	_conferir(is_equal_approx(jogador.velocity.y, impulso + gravidade),
			"%s restaura a gravidade ao soltar a seta" % nome)
	if jogador is TutorialPlayer:
		Input.action_press("dash")
		_tecla_baixo(KEY_DOWN, true)
		await _quadros(2)
		Input.action_release("dash")
		var velocidade_dash := TutorialPlayer.DASH_SPEED_RIGHT if jogador.dash_direction > 0.0 else TutorialPlayer.DASH_SPEED_LEFT
		_conferir(jogador.dashing and jogador.velocity.y == 0.0
				and jogador.velocity.x == jogador.dash_direction * velocidade_dash,
				"%s preserva a velocidade do dash aéreo" % nome)
		_tecla_baixo(KEY_DOWN, false)


func _verificar_bloqueios_tutorial(fase: Tutorial, jogador: TutorialPlayer) -> void:
	var origem := jogador.position
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	_conferir(jogador.animated_sprite.animation == &"Aparecendo"
			and jogador.velocity == Vector2.ZERO and jogador.position == origem,
			"%s bloqueia Fast Fall durante o aparecimento" % fase.name)
	_tecla_baixo(KEY_S, false)
	await _esperar_chao(jogador, jogador.animated_sprite)
	_conferir(not jogador.can_move and fase.current_state == Tutorial.State.MOVE_STEP,
			"%s mantém a primeira instrução obrigatória" % fase.name)

	_tecla(KEY_D, true)
	await _quadros(2)
	_tecla(KEY_D, false)
	jogador.position.x = 250.0
	await _pular()
	await _quadros(6)
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	_conferir(jogador.can_move and jogador.velocity.y > 250.0,
			"%s permite Fast Fall depois de iniciar a corrida" % fase.name)
	jogador.can_move = false
	var gravidade := jogador.get_gravity().y / 60.0
	var velocidade_antes := jogador.velocity.y
	await _quadros(1)
	_conferir(not jogador.can_move and is_equal_approx(jogador.velocity.y, velocidade_antes + gravidade),
			"%s retoma a gravidade normal ao bloquear o controle no ar" % fase.name)
	_tecla_baixo(KEY_S, false)
	fase.trigger_car_tutorial()
	await _esperar_chao(jogador, jogador.animated_sprite)
	await _tocar_tecla(KEY_W)
	_conferir(jogador.can_move and fase.current_state == Tutorial.State.FIRST_JUMP_STEP,
			"%s só avança após a ação de pular" % fase.name)
	for _quadro in 40:
		if fase.current_state == Tutorial.State.DOUBLE_JUMP_STEP:
			break
		await _quadros(1)
	var altura := jogador.position.y
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(2)
	_conferir(fase.current_state == Tutorial.State.DOUBLE_JUMP_STEP and jogador.tutorial_vertical_locked
			and jogador.position.y == altura and jogador.velocity.y == 0.0,
			"%s ignora a seta enquanto aguarda o pulo duplo" % fase.name)
	_tecla_baixo(KEY_DOWN, false)
	await _tocar_tecla(KEY_W)
	for _quadro in 40:
		if fase.current_state == Tutorial.State.DASH_STEP:
			break
		await _quadros(1)
	await _tocar_tecla(KEY_SHIFT)
	await _quadros(40)
	_tecla_baixo(KEY_DOWN, false)


func _esperar_chao(jogador: CharacterBody2D, sprite: AnimatedSprite2D) -> void:
	for _i in 100:
		if jogador.is_on_floor() and sprite.animation != &"Aparecendo":
			return
		await _quadros(1)


func _verificar_limite() -> void:
	_jogador.position = Vector2(950, 40)
	_jogador.velocity = Vector2.ZERO
	await _quadros(2)
	_jogador.fast_fall_enabled = false
	_jogador.velocity.y = _jogador.fast_fall_max_speed
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, _jogador.fast_fall_max_speed + _gravidade_por_quadro),
			"com Fast Fall desabilitado, a gravidade normal pode ultrapassar seu limite")
	_tecla_baixo(KEY_S, false)
	await _quadros(1)
	_jogador.fast_fall_enabled = true
	var velocidade_anterior := _jogador.velocity.y
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	_conferir(is_equal_approx(_jogador.velocity.y, velocidade_anterior),
			"ativar acima do limite preserva a velocidade adquirida")
	_tecla_baixo(KEY_S, false)
	await _quadros(1)


func _verificar_carro() -> void:
	_jogador.position = Vector2(950, 40)
	_jogador.velocity = Vector2(-_fase.esteira.get_scroll_speed(), 0.0)
	var carro := (load("res://Scenes/Carros/carro_vermelho.tscn") as PackedScene).instantiate() as Carro
	carro.position = Vector2(1120, 497)
	_fase.trafego.add_child(carro)
	await _quadros(2)
	_tecla_baixo(KEY_S, true)
	var pico := 0.0
	for _i in 60:
		await _quadros(1)
		pico = maxf(pico, _jogador.velocity.y)
		if _jogador.is_on_floor():
			break
	_conferir(is_equal_approx(pico, _jogador.fast_fall_max_speed), "queda alcança o limite configurado")
	_conferir(_jogador._is_on_car() and _jogador.health == Player.MAX_HEALTH, "pouso no teto do carro em movimento")
	var distancia := _jogador.position.x - carro.position.x
	await _quadros(5)
	_conferir(_jogador._is_on_car() and absf(_jogador.position.x - carro.position.x - distancia) < 1.0,
			"carro transporta o jogador após o pouso")
	_tecla_baixo(KEY_S, false)
	carro.queue_free()
	await _quadros(15)


func _verificar_fora_da_tela_e_saida() -> void:
	_jogador.position.x = -120.0
	await _quadros(2)
	await _pular()
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(1)
	_conferir(not _fase.em_batalha and _fase.sobrevivencia.indicador.visible and _jogador.velocity.y > 250.0,
			"Fast Fall funciona fora da tela durante a corrida")
	_tecla_baixo(KEY_DOWN, false)
	await _quadros(20)
	_fase._ao_chegar_na_esquina(_fase.percurso.paradas[0], true)
	_fase.ate_inimigo = 1000.0
	await _pular()
	_tecla_baixo(KEY_S, true)
	await _quadros(1)
	_conferir(_fase.em_batalha and _fase.sobrevivencia.indicador.visible and _jogador.velocity.y > 250.0,
			"Fast Fall funciona fora da tela durante a batalha")
	_tecla_baixo(KEY_S, false)
	await _quadros(20)

	_jogador.position.x = 900.0
	await _pular()
	_fase.sobrevivencia.desativar()
	_fase.encerrada = true
	_jogador.start_exit_run()
	_tecla_baixo(KEY_DOWN, true)
	await _quadros(1)
	_conferir(_jogador.velocity.y < 0.0, "corrida de encerramento ignora Fast Fall no ar")
	var saidas: Array[int] = []
	_jogador.left_screen_after_finish.connect(func() -> void: saidas.append(1))
	await _quadros(180)
	_conferir(saidas.size() == 1 and _jogador.position.x > 1190.0,
			"corrida de encerramento pousa e sinaliza a saída completa")
	_tecla_baixo(KEY_DOWN, false)


func _pular() -> void:
	Input.action_press("pular")
	await _quadros(2)
	Input.action_release("pular")


func _tecla_baixo(tecla: Key, pressionada: bool) -> void:
	_tecla(tecla, pressionada)


func _tocar_tecla(tecla: Key) -> void:
	_tecla(tecla, true)
	await _quadros(2)
	_tecla(tecla, false)


func _tecla(tecla: Key, pressionada: bool) -> void:
	var evento := InputEventKey.new()
	evento.physical_keycode = tecla
	evento.pressed = pressionada
	Input.parse_input_event(evento)
	Input.flush_buffered_events()


func _quadros(total: int) -> void:
	for _i in total:
		await process_frame


func _conferir(condicao: bool, descricao: String) -> void:
	_verificacoes += 1
	if not condicao:
		_falhas += 1
		printerr("FALHA: ", descricao)
