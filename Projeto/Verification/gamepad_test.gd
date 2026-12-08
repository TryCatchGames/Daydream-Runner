extends SceneTree
## Use um perfil user:// de teste e execute com --headless --fixed-fps 60 --script res://Verification/gamepad_test.gd.
## Use -- --ranking para testar o leaderboard e -- --capturar para capturar as interfaces com vídeo.

const InputService := preload("res://Scripts/game_input.gd")
const DEVICE := 3
const MAIN := "res://Scenes/Menus/menu_principal.tscn"
const EXTRAS := "res://Scenes/Menus/extras.tscn"
const PHASES := "res://Scenes/Menus/selecao_fases.tscn"
const SAVES := "res://Scenes/Menus/selecionar_save.tscn"
const PHASE_DIR := "res://Scenes/Fases/"
const PLAYABLE := ["Level_1", "Level_2", "Level_3", "Level_4", "Level_5", "Tutorial", "BossFight", "FaseBatalha"]

var _controls: InputService
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	_controls = root.get_node("GameInput")
	if "--ranking" not in OS.get_cmdline_user_args():
		await _test_player("player")
		await _test_player("player_kunai")
		await _test_menus()
		await _test_device_change()
		await _test_tutorial("Level_1")
		await _test_tutorial("Tutorial")
		await _test_pause_in_phases()
		await _test_defeat_options()
	await _test_initials()
	await _test_phase_results()
	print("GAMEPAD: %d verificações, %d falhas" % [_checks, _failures])
	quit(1 if _failures else 0)


func _test_player(scene_name: String) -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var floor_body := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(4000, 40)
	collider.shape = floor_shape
	floor_body.position = Vector2(640, 520)
	floor_body.add_child(collider)
	arena.add_child(floor_body)
	var scene := load("res://Scenes/Personagens/%s.tscn" % scene_name) as PackedScene
	var player = scene.instantiate()
	player.position = Vector2(640, 490)
	arena.add_child(player)
	for _index in 180:
		if player.is_on_floor() and player.animated_sprite.animation != &"Aparecendo":
			break
		await process_frame
	_check(player.is_on_floor(), "%s no piso de teste" % scene_name)
	var ground_y: float = player.position.y

	_key(KEY_D, true)
	await _frames(2)
	var keyboard_speed: float = player.velocity.x
	_key(KEY_D, false)
	_axis(JOY_AXIS_LEFT_X, 0.22)
	await _frames(5)
	_check(player.velocity.x == 0 and not _controls.using_gamepad(), "%s ignora drift" % scene_name)
	_axis(JOY_AXIS_LEFT_X, 0.31)
	await _frames(2)
	_check(keyboard_speed > 0.0 and player.velocity.x == keyboard_speed and _controls.using_gamepad(),
			"%s analógico para a direita usa velocidade de D" % scene_name)
	_axis(JOY_AXIS_LEFT_X, -0.37)
	await _frames(2)
	_check(player.velocity.x == -keyboard_speed, "%s analógico esquerdo no sentido A" % scene_name)
	_button(JOY_BUTTON_DPAD_LEFT, true)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _frames(2)
	_check(player.velocity.x == -keyboard_speed, "%s direcional segue ativo ao soltar o analógico" % scene_name)
	_button(JOY_BUTTON_DPAD_LEFT, false)
	await _frames(5)
	_check(player.velocity.x == 0, "%s soltar o direcional encerra o movimento" % scene_name)

	_button(JOY_BUTTON_A, true)
	await _frames(2)
	_check(player.velocity.y < -400.0, "%s salto no A/Cruz" % scene_name)
	await _frames(70)
	_check(player.is_on_floor() and player.air_jump_available, "%s A mantido não repete o salto" % scene_name)
	_button(JOY_BUTTON_A, false)
	await _tap(JOY_BUTTON_A)
	_axis(JOY_AXIS_LEFT_X, 0.8)
	_axis(JOY_AXIS_LEFT_Y, 0.32)
	await _frames(2)
	_check(player.velocity.y < 0.0, "%s diagonal leve não cancela a subida" % scene_name)
	_axis(JOY_AXIS_LEFT_Y, 0.86)
	await _frames(2)
	_check(player.velocity.y > 250.0, "%s Fast Fall com analógico" % scene_name)
	await _tap(JOY_BUTTON_A)
	_check(player.velocity.y < -350.0 and not player.air_jump_available,
			"%s pulo duplo tem prioridade e exige novo movimento para Fast Fall" % scene_name)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(2)
	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(2)
	_check(player.velocity.y > 250.0, "%s Fast Fall no direcional" % scene_name)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(60)

	player.position.y = ground_y - 34.0
	player.velocity.y = 160.0
	await _frames(2)
	player.air_jump_available = false
	await _tap(JOY_BUTTON_A)
	_check(player._jump_buffer.has_pending(), "%s toque antecipado entra no Jump Buffer" % scene_name)
	await _frames(12)
	_check(player.velocity.y < 0.0 and not player._jump_buffer.has_pending(),
			"%s Jump Buffer consome o toque ao pousar" % scene_name)
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(player.dashing and player.velocity.y == 0.0, "%s dash no RB/R1" % scene_name)
	await _frames(65)

	await _tap(JOY_BUTTON_X)
	_check(player.animated_sprite.animation == &"Attack1Sword", "%s melee no X/Quadrado" % scene_name)
	await _tap(JOY_BUTTON_X)
	_check(player.combo_request, "%s segundo toque prepara o combo" % scene_name)
	for frame in 60:
		if player.animated_sprite.animation == &"Attack2Sword":
			break
		await process_frame
	_check(player.animated_sprite.animation == &"Attack2Sword", "%s segundo ataque do combo" % scene_name)
	await _frames(70)
	_check(not player.attack_held and not player.attacking, "%s termina o combo ao soltar X" % scene_name)

	if scene_name == "player":
		await _test_shuriken(arena, player)
	arena.queue_free()
	await _frames(2)


func _test_shuriken(arena: Node, player) -> void:
	var progress := root.get_node("SaveManager")
	var was_unlocked: bool = progress.shuriken_unlocked
	progress.shuriken_unlocked = false
	player.shuriken_enabled = true
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(2)
	_check(not player.shooting, "RT/R2 respeita o desbloqueio")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	progress.shuriken_unlocked = true
	player.shuriken_enabled = false
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	await _frames(2)
	_check(not player.shooting, "RT/R2 respeita a restrição da fase")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	player.shuriken_enabled = true
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.21)
	await _frames(2)
	_check(not player.shooting, "gatilho abaixo da deadzone")

	_axis(JOY_AXIS_RIGHT_X, -0.76)
	_axis(JOY_AXIS_RIGHT_Y, -0.66)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	_mouse_move(Vector2(1100, 260))
	await _frames(2)
	_check(player.animated_sprite.flip_h and player.shooting and _projectile(arena) == null,
			"mira diagonal controla o sprite antes do quadro de lançamento")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	var shot := await _wait_for_projectile(arena)
	_check(shot != null and shot.get("direction").is_equal_approx(Vector2(-0.76, -0.66).normalized()),
			"trajetória diagonal do controle independe do cursor e se mantém durante a animação")
	_check(shot != null and shot.get("damage") == 1 and is_equal_approx(shot.get("speed"), 650.0),
			"projétil mantém dano e velocidade")
	if shot != null:
		shot.queue_free()
	await _frames(60)
	_check(_projectile(arena) == null and not player.shooting, "segurar RT/R2 não repete o disparo")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.12)
	_axis(JOY_AXIS_RIGHT_Y, -0.1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	shot = await _wait_for_projectile(arena)
	_check(shot != null and shot.get("direction") == Vector2.LEFT, "analógico neutro dispara para o lado do sprite")
	if shot != null:
		shot.queue_free()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(5)
	_check(_projectile(arena) == null, "novo toque de RT/R2 respeita a recarga")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(60)

	var aim := Vector2(1040, 140)
	_mouse_move(aim)
	var first_mouse: Vector2 = player.get_global_mouse_position()
	_key(KEY_Q, true)
	await _frames(2)
	_key(KEY_Q, false)
	var second_aim := Vector2(1080, 280)
	_mouse_move(second_aim)
	var sampled_mouse: Vector2 = player.get_global_mouse_position()
	var expected_mouse_direction: Vector2 = player.ponto_disparo.global_position.direction_to(sampled_mouse)
	shot = await _wait_for_projectile(arena)
	_check(shot != null and player.animated_sprite.flip_h == (first_mouse.x < player.global_position.x)
			and not _controls.using_gamepad() and shot.get("direction").is_equal_approx(expected_mouse_direction),
			"Q conserva a mira do cursor no quadro do disparo")
	if shot != null:
		shot.queue_free()
	await _frames(60)
	_mouse_button(MOUSE_BUTTON_RIGHT, second_aim, true)
	await _frames(2)
	_mouse_button(MOUSE_BUTTON_RIGHT, second_aim, false)
	shot = await _wait_for_projectile(arena)
	_check(shot != null and shot.get("direction").is_equal_approx(expected_mouse_direction),
			"clique direito conserva a shuriken pelo cursor")
	progress.shuriken_unlocked = was_unlocked


func _test_menus() -> void:
	await _open(MAIN)
	_check(_focused("Jogar"), "menu principal começa em Jogar")
	await _capture("menu")
	_axis(JOY_AXIS_LEFT_Y, 0.83)
	await _frames(4)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_check(_focused("CarregarJogo"), "analógico navega um item por movimento")
	await _tap(JOY_BUTTON_A)
	_check(current_scene.scene_file_path == SAVES and _focused("Select"), "Carregar oferece o primeiro slot em foco")
	await _tap(JOY_BUTTON_B)
	_check(current_scene.scene_file_path == MAIN, "B/Círculo volta de Carregar")
	for _index in 3:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("MusicMute"), "alcança o alto-falante do menu")
	var music := root.get_node("MusicSettings")
	var was_muted: bool = music.is_menu_muted()
	await _tap(JOY_BUTTON_A)
	_check(music.is_menu_muted() != was_muted, "silencia música do menu")
	await _tap(JOY_BUTTON_A)
	_check(music.is_menu_muted() == was_muted, "restaura música do menu")
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_A)
	_check(current_scene.scene_file_path == EXTRAS and _focused("Creditos"), "entra em Extras")
	await _tap(JOY_BUTTON_A)
	_check(_focused("Voltar") and current_scene.scene_file_path.ends_with("/créditos.tscn"), "abre os créditos com foco no retorno")
	await _tap(JOY_BUTTON_B)
	set_meta("terminou", false)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	_check(_focused("OK"), "aviso modal recebe foco")
	await _tap(JOY_BUTTON_DPAD_UP)
	_check(_focused("OK"), "foco não atravessa o aviso modal")
	await _tap(JOY_BUTTON_B)
	_check(_focused("SelecionarFase"), "B fecha o aviso e restaura o foco")
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_A)
	_check(_focused("SelecionarFase"), "A confirma o botão OK do aviso")
	set_meta("terminou", true)
	await _tap(JOY_BUTTON_A)
	_check(current_scene.scene_file_path == PHASES and _focused("Nivel1"), "seleção começa na Fase 1")
	for _index in 4:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("Voltar"), "avança pelas quatro fases e pula a fase indisponível")
	await _tap(JOY_BUTTON_B)
	_check(current_scene.scene_file_path == EXTRAS, "B volta da seleção de fases")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_A)
	_check(current_scene.scene_file_path == PHASE_DIR + "Level_1.tscn", "chega ao tutorial com o controle pelo menu")


func _test_tutorial(phase: String) -> void:
	await _open(PHASE_DIR + phase + ".tscn")
	var tutorial = current_scene
	await _frames(70)
	_axis(JOY_AXIS_RIGHT_X, 0.7)
	_check("direcional" in tutorial.label_tutorial.text and not tutorial.player.can_move, "%s indica o controle com o jogador travado" % phase)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_mouse_move(Vector2(120, 120))
	_axis(JOY_AXIS_LEFT_X, 0.12)
	_check("Aperte D" in tutorial.label_tutorial.text, "%s volta ao teclado sem alternar por drift" % phase)
	_axis(JOY_AXIS_LEFT_X, 0.82)
	await _frames(2)
	_check(tutorial.current_state == 1 and tutorial.player.can_move, "%s aceita movimento para a direita" % phase)
	if DisplayServer.get_name() == "headless":
		tutorial.trigger_car_tutorial()
	else:
		for _index in 210:
			if tutorial.current_state == 2:
				break
			await process_frame
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_check(tutorial.current_state == 2 and not tutorial.player.can_move and "A/Cruz" in tutorial.label_tutorial.text,
			"%s anuncia o salto e para no carro" % phase)
	if phase == "Level_1":
		await _capture("tutorial")
	await _tap(JOY_BUTTON_A)
	_check(tutorial.current_state == 3 and tutorial.player.velocity.y < 0.0, "%s A já executa o salto que conclui a etapa" % phase)
	await _tap(JOY_BUTTON_A)
	_check(not tutorial.player.air_jump_available and tutorial.player.velocity.y < 0.0, "%s A novamente faz o pulo duplo" % phase)


func _test_device_change() -> void:
	await _open(MAIN)
	_button(JOY_BUTTON_A, true)
	_check(_controls.using_gamepad() and Input.is_action_pressed(&"ui_accept"), "confirmação aguarda soltura")
	# A Godot zera o estado por dispositivo antes de emitir o sinal nativo.
	Input.action_release(&"ui_accept")
	Input.action_release(&"pular")
	Input.joy_connection_changed.emit(DEVICE, false)
	_check(not _controls.using_gamepad() and _focused("Jogar"), "perda do controle mantém o foco e volta aos avisos de teclado")
	_button(JOY_BUTTON_A, false)
	await _frames(2)
	_check(current_scene.scene_file_path == MAIN, "soltura de uma confirmação cancelada não inicia a fase")
	Input.joy_connection_changed.emit(DEVICE, true)
	await _tap(JOY_BUTTON_A)
	_check(current_scene.scene_file_path == PHASE_DIR + "Level_2.tscn" and _controls.using_gamepad(),
			"controle volta a confirmar após reconectar")


func _test_pause_in_phases() -> void:
	for phase in PLAYABLE:
		await _open(PHASE_DIR + phase + ".tscn")
		var overlay := current_scene.get_node("HUD/PauseMenu") as CanvasLayer
		_check(overlay.find_child("Sair", true, false) == null, "%s pausa sem botão de fechar o jogo" % phase)
		if phase == "Level_2":
			await _frames(90)
		await _tap(JOY_BUTTON_B)
		_check(not paused, "%s B não abre a pausa" % phase)
		await _tap(JOY_BUTTON_START)
		_check(paused and overlay.visible and _focused("Resume"), "%s Start/Options abre a pausa" % phase)
		if phase == "Level_2":
			await _test_volume()
		# Pressão e soltura no mesmo quadro exercitam a sobreposição de A com pular.
		_button(JOY_BUTTON_A, true)
		_button(JOY_BUTTON_A, false)
		await _frames(2)
		_check(not paused and not overlay.visible, "%s retoma com A" % phase)
		if phase == "Level_2":
			var player := current_scene.get_node("Player") as CharacterBody2D
			_check(player.is_on_floor() and not player._jump_buffer.has_pending(), "A da pausa não vira salto ou Jump Buffer")
		await _tap(JOY_BUTTON_START)
		await _tap(JOY_BUTTON_START)
		_check(not paused, "%s retoma com Start/Options" % phase)
	await _tap(JOY_BUTTON_START)
	await _tap(JOY_BUTTON_B)
	_check(not paused, "B/Círculo fecha a pausa")
	await _tap(JOY_BUTTON_START)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	_check(not paused and current_scene.scene_file_path == MAIN, "A em Voltar ao menu sai da fase e despausa a árvore")


func _test_volume() -> void:
	var music := root.get_node("MusicSettings")
	var old_volume: int = music.get_volume_percent()
	music.set_volume_percent(61)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(_focused("Mute"), "foco alcança Silenciar na pausa")
	await _tap(JOY_BUTTON_A)
	_check(music.get_volume_percent() == 0, "controle silencia a trilha da fase")
	await _tap(JOY_BUTTON_A)
	_check(music.get_volume_percent() == 61, "controle restaura o último volume")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("Volume") and root.gui_get_focus_owner().get_node("FocusOutline").visible,
			"foco realça o slider")
	_axis(JOY_AXIS_LEFT_X, -0.86)
	await _frames(2)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_check(music.get_volume_percent() == 60, "analógico ajusta o volume")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(music.get_volume_percent() == 61, "direcional ajusta o volume")
	await _capture("pause")
	music.set_volume_percent(old_volume)
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_DPAD_UP)
	_check(_focused("Resume"), "retorna do slider ao botão Continuar")


func _test_defeat_options() -> void:
	for phase: String in ["Level_2", "Level_3", "Level_4"]:
		var path := PHASE_DIR + phase + ".tscn"
		await _open(path)
		var old_scene := current_scene
		old_scene.get_node("Player").take_damage(99)
		_check(_focused("Reiniciar") or _focused("Retry"), "%s derrota foca nova tentativa" % phase)
		if phase == "Level_3":
			await _tap(JOY_BUTTON_DPAD_DOWN)
			_check(_focused("Menu"), "derrota do chefe também permite focar o menu")
			await _tap(JOY_BUTTON_B)
			_check(current_scene.scene_file_path == MAIN, "B retorna da derrota do chefe")
		else:
			await _tap(JOY_BUTTON_A)
			_check(not is_instance_valid(old_scene) and current_scene.scene_file_path == path, "%s A reinicia após a derrota" % phase)
			current_scene.get_node("Player").take_damage(99)
			await _tap(JOY_BUTTON_B)
			_check(current_scene.scene_file_path == MAIN, "%s B volta ao menu após a derrota" % phase)


func _test_initials() -> void:
	var scene := load("res://Scenes/Menus/leaderboard_results.tscn") as PackedScene
	var leaderboard := load("res://Scripts/leaderboard.gd") as Script
	var results = scene.instantiate()
	root.add_child(results)
	var phase_id := "level_4"
	var run = leaderboard.Run.new(phase_id, 500)
	results.present(run, 4, "Volta para casa", true)
	await _frames(30)
	var entry := results.get_node("%Initials") as LineEdit
	_check(_focused("Initials"), "classificação foca as iniciais")
	for _press in 3:
		await _tap(JOY_BUTTON_A)
	_check(entry.text.is_empty() and results.get_node("%Save").disabled and not run.saved,
		"A não preenche nem confirma um nickname vazio")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(entry.text == "9" and entry.get_selected_text() == "9" and results.get_node("%Save").disabled,
		"o direcional preenche apenas a posição editada")
	await _tap(JOY_BUTTON_DPAD_UP)
	_check(entry.text == "A", "o alfabeto volta do 9 para o A")
	for _press in 10:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(entry.text == "0", "o controle percorre os dígitos")
	await _tap(JOY_BUTTON_A)
	_axis(JOY_AXIS_LEFT_Y, -0.9)
	await _frames(4)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_check(entry.text == "0A" and entry.get_selected_text() == "A", "analógico preenche a segunda posição")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_B)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	await _tap(JOY_BUTTON_B)
	_check(_focused("Continue") and not run.saved, "B recua e permite continuar sem salvar")
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	for _press in 10:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	for _press in 3:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("A/Cruz: salvar" in results.get_node("%Status").text, "último caractere indica a confirmação do nickname")
	await _capture("iniciais")
	await _tap(JOY_BUTTON_A)
	_check(run.saved and run.entries[0].initials == "007" and _focused("Replay"), "salva nickname numérico pelo controle")
	var reloaded = leaderboard.Run.new(phase_id, 420)
	_check(reloaded.entries.size() == 1 and reloaded.entries[0].initials == "007", "recupera zeros à esquerda")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("Continue"), "foco alterna entre Jogar novamente e Continuar")
	results.queue_free()
	await _frames(2)
	results = scene.instantiate()
	root.add_child(results)
	var keyboard_run = leaderboard.Run.new(phase_id, 600)
	results.present(keyboard_run, 4, "Volta para casa", true)
	for letter in [KEY_G, KEY_H, KEY_I]:
		_key(letter, true, letter + 32)
		await _frames(1)
		_key(letter, false)
	_key(KEY_ENTER, true)
	await _frames(1)
	_key(KEY_ENTER, false)
	_check(keyboard_run.saved and keyboard_run.entries[0].initials == "GHI", "teclado digita e salva as iniciais")
	results.queue_free()
	await _frames(2)


func _test_phase_results() -> void:
	root.get_node("SaveManager").select_slot(1)
	await _open(PHASE_DIR + "Level_2.tscn")
	current_scene.call("_concluir")
	await _frames(75)
	_check(current_scene.has_node("Results"), "conclusão da Fase 2 entrega o ranking")
	await _tap(JOY_BUTTON_START)
	_check(not paused, "resultado não abre a pausa por cima do ranking")
	if _focused("Initials"):
		await _tap(JOY_BUTTON_B)
	elif _focused("Replay"):
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("Continue"), "permite seguir da Fase 2 sem gravar iniciais")
	await _tap(JOY_BUTTON_A)
	_check(await _wait_for_phase("Level_3"), "A em Continuar leva ao chefe da campanha")
	if current_scene.scene_file_path != PHASE_DIR + "Level_3.tscn":
		return
	current_scene.get_node("Boss1").take_damage(999)
	for _frame in 300:
		if current_scene.has_node("Results"):
			break
		await process_frame
	_check(current_scene.has_node("Results"), "a vitória na Fase 3 oferece registrar o recorde")
	if not current_scene.has_node("Results"):
		return
	if _focused("Initials"):
		await _tap(JOY_BUTTON_B)
	elif _focused("Replay"):
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)
	_check(await _wait_for_phase("Level_4"), "vitória do chefe leva à Fase 4")
	if current_scene.scene_file_path != PHASE_DIR + "Level_4.tscn":
		return
	await _frames(70)
	_axis(JOY_AXIS_RIGHT_Y, -0.9)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	var shot := await _wait_for_projectile(current_scene)
	_check(shot != null and shot.get("direction") == Vector2.UP, "Fase 4 aceita tiro vertical após desbloqueio real")
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func _wait_for_phase(phase: String) -> bool:
	var expected := PHASE_DIR + phase + ".tscn"
	for _frame in 450:
		if current_scene != null and current_scene.scene_file_path == expected:
			return true
		await process_frame
	return false


func _open(path: String) -> void:
	if change_scene_to_file(path) != OK:
		_check(false, "carregamento de " + path)
		return
	await scene_changed
	await _frames(2)


func _focused(expected: StringName) -> bool:
	var focus := root.gui_get_focus_owner()
	return focus != null and focus.name == expected


func _frames(count: int) -> void:
	for _frame in count:
		await process_frame


func _tap(index: JoyButton) -> void:
	_button(index, true)
	await _frames(2)
	_button(index, false)
	await _frames(2)


func _button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = DEVICE
	event.button_index = index
	event.pressed = pressed
	_send(event)


func _axis(index: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE
	event.axis = index
	event.axis_value = value
	_send(event)


func _key(code: Key, pressed: bool, unicode := 0) -> void:
	var event := InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.keycode = code
	event.physical_keycode = code
	event.unicode = unicode
	event.pressed = pressed
	_send(event)


func _mouse_move(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_MOUSE
	event.position = position
	event.global_position = position
	event.relative = Vector2(12, 0)
	event.screen_relative = event.relative
	_send(event)


func _mouse_button(index: MouseButton, position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = InputEvent.DEVICE_ID_MOUSE
	event.button_index = index
	event.position = position
	event.global_position = position
	event.pressed = pressed
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _projectile(arena: Node) -> Area2D:
	for child in arena.get_children():
		if child.scene_file_path.ends_with("/shuriken.tscn") and not child.is_queued_for_deletion():
			return child as Area2D
	return null


func _wait_for_projectile(arena: Node) -> Area2D:
	for _frame in 25:
		var projectile := _projectile(arena)
		if projectile != null:
			return projectile
		await process_frame
	return null


func _capture(name: String) -> void:
	if "--capturar" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("user://controle_%s.png" % name)
	_check(result == OK, "captura da interface: " + name)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FALHA: ", description)
