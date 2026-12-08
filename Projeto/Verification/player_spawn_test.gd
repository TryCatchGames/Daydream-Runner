extends SceneTree
## Execute com --fixed-fps 60 usando APPDATA isolado e informe seu user:// em DAYDREAM_SPAWN_TEST_USER_DIR.
## Em uma execução com renderização, acrescente -- --capture para registrar as entradas com e sem CRT.

const PHASE := "res://Scenes/Fases/Level_%d.tscn"
const MENU := "res://Scenes/Menus/menu_principal.tscn"
const CAPTURES := "res://.godot/player-spawn"
const ACTION_KEYS := [KEY_D, KEY_W, KEY_S, KEY_SHIFT, KEY_J]

var _checks := 0
var _failures := 0
var _capture := false
var _saves: Node
var _crt: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var expected := OS.get_environment("DAYDREAM_SPAWN_TEST_USER_DIR").replace("\\", "/")
	if expected.is_empty() or expected != OS.get_user_data_dir():
		push_error("Use um perfil isolado e informe o user:// em DAYDREAM_SPAWN_TEST_USER_DIR.")
		quit(1)
		return
	_saves = root.get_node("SaveManager")
	_crt = root.get_node("CRTEffect")
	create_timer(320.0).timeout.connect(func() -> void:
		printerr("FALHA: tempo de verificação excedido")
		quit(1)
	)
	_capture = DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args()
	if _capture:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(960, 540)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURES))
	for use_crt: bool in [false, true]:
		_crt.crt_enabled = use_crt
		for phase in range(1, 6):
			await _open(PHASE % phase)
			await _check_spawn(phase)
	if not _capture:
		await _level_two_route()
		await _entry_points()
	print("SPAWN DO JOGADOR: %d verificações, %d falhas" % [_checks, _failures])
	quit(int(_failures != 0))


func _check_spawn(phase: int) -> void:
	var level := current_scene
	var player := level.get_node("Player")
	var sprite: AnimatedSprite2D = player.animated_sprite
	var spawn_count := [0]
	player.spawn.finished.connect(func() -> void: spawn_count[0] += 1)
	var origin: Vector2 = player.global_position
	var score: ScoreSystem = level.get_node("HUD/ScoreSystem")
	var conveyor := level.get_node_or_null("Esteira")
	var manager := level.get_node_or_null("CarSpawnManager")
	var road = conveyor.get_node("Estrada").runtime_renderer if conveyor else null
	var road_offset: Vector2 = road.scroll_offset if road else Vector2.ZERO
	var boss = level.get_node_or_null("Boss1") if phase == 3 else level.get_node_or_null("ChefeFinal")
	var boss_origin: Vector2 = boss.position if boss else Vector2.ZERO
	var partial := false
	var uninterrupted := true
	var stationary := true
	var threats_idle := true
	var opacity := _opacity(sprite)
	_check(is_zero_approx(opacity) and player.spawn.in_progress, "Fase %d começa invisível" % phase)
	for key in ACTION_KEYS:
		_key(key, true)
	Input.action_press(&"shuriken")
	for frame in 80:
		if not player.spawn.in_progress:
			break
		var next_opacity := _opacity(sprite)
		partial = partial or (next_opacity > 0.0 and next_opacity < 1.0)
		uninterrupted = uninterrupted and next_opacity + 0.01 >= opacity
		opacity = next_opacity
		stationary = stationary and player.global_position == origin and player.velocity == Vector2.ZERO
		threats_idle = threats_idle and player.health == player.MAX_HEALTH
		threats_idle = threats_idle and not player.dashing and not player.attacking
		threats_idle = threats_idle and player.get("shooting") != true
		threats_idle = threats_idle and score.get_score() == 0 and score.get_current_combo() == 0
		if conveyor:
			stationary = stationary and conveyor.percurso.distancia == 0.0 and conveyor.get_scroll_speed() == 0.0
			stationary = stationary and road.scroll_offset == road_offset
			threats_idle = threats_idle and not manager.is_spawning()
			for group in ["Trafego", "Inimigos", "Coletas"]:
				var container := level.get_node_or_null(group)
				threats_idle = threats_idle and (container == null or container.get_child_count() == 0)
		if phase == 2:
			threats_idle = threats_idle and level.ate_obstaculo == 2.0 and level.ate_coleta == 7.0
		if phase == 3:
			threats_idle = threats_idle and boss.position == boss_origin and not boss.is_physics_processing()
		if phase == 5:
			threats_idle = threats_idle and boss.state == InimigoBossFinal.State.START
		if _capture and frame in [0, 22]:
			await _capture_frame(phase, "%02d" % frame)
		if phase == 2 and frame == 25 and not _capture:
			await _test_pause(player)
		await process_frame
	_check(partial and uninterrupted, "Fase %d tem transparência intermediária sem flash" % phase)
	_check(stationary, "Fase %d preserva posição e percurso durante a entrada" % phase)
	_check(threats_idle, "Fase %d bloqueia ações, ameaças, spawns e pontuação durante a entrada" % phase)
	_check(spawn_count[0] == 1 and is_equal_approx(_opacity(sprite), 1.0), "Fase %d conclui uma vez com opacidade normal" % phase)
	if _capture:
		await _capture_frame(phase, "fim")
	await _frames(5)
	_check(not player.attacking and not player.dashing and player.get("shooting") != true, "Fase %d descarta os toques da entrada" % phase)
	_check(player.position.x <= origin.x, "Fase %d descarta a direção mantida durante a entrada" % phase)
	for key in ACTION_KEYS:
		_key(key, false)
	Input.action_release(&"shuriken")
	await _frames(2)
	match phase:
		1:
			var tutorial := level.get_node("TutorialManager")
			_check(tutorial.current_state == tutorial.State.MOVE_STEP and not player.can_move and not conveyor.scrolling_enabled, "Fade não avança a instrução nem inicia a esteira do Tutorial")
			await _tap(KEY_D)
			_check(tutorial.current_state == tutorial.State.WAITING_CAR and conveyor.percurso.distancia > 0 and not manager.is_spawning(), "Novo toque inicia a demonstração original do Tutorial")
			if _capture and not _crt.crt_enabled:
				await _complete_movement_tutorial(tutorial, manager)
		2:
			_check(conveyor.percurso.distancia > 0 and manager.is_spawning(), "Fase 2 inicia o percurso e agenda o primeiro carro após o fade")
			await _tap(KEY_W)
			_check(player.velocity.y < 0.0, "Fase 2 aceita um novo pulo após a entrada")
		3:
			_check(boss.is_physics_processing() and level.intro_label.visible and not player.katana_unlocked, "Fase 3 libera o chefe com o aviso existente e a katana ainda por coletar")
			var katana := level.get_node("KatanaPickup") as Area2D
			player.global_position = katana.global_position
			await _frames(4)
			_check(player.katana_unlocked, "Fase 3 permite coletar a katana na arena")
		4:
			_check(level.popup_shuriken_aberto and conveyor.percurso.distancia == 0.0 and not manager.is_spawning(), "Fase 4 aguarda o popup mesmo após o fade")
			await _tap(KEY_ENTER)
			_check(not level.popup_shuriken_aberto and player.is_physics_processing() and manager.is_spawning(), "Fechar o popup após o fade inicia a Fase 4")
		5:
			_check(boss.state == InimigoBossFinal.State.START and level.boss_intro.visible, "Fase 5 conserva a apresentação do chefe")
			await _tap(KEY_W)
			_check(player.velocity.y < 0.0, "Fase 5 libera o jogador após a materialização")
			for frame in 300:
				if boss.state != InimigoBossFinal.State.START:
					break
				await process_frame
			_check(boss.state != InimigoBossFinal.State.START, "O chefe final entra em combate após sua apresentação")


func _test_pause(player: Node) -> void:
	await _tap(KEY_ESCAPE)
	var opacity := _opacity(player.animated_sprite)
	await _frames(35)
	_check(paused and player.spawn.in_progress and _opacity(player.animated_sprite) == opacity, "Pausa congela o fade e adia a liberação do gameplay")
	await _tap(KEY_ESCAPE)
	_check(not paused and player.spawn.in_progress, "Retomar continua a mesma entrada")


func _complete_movement_tutorial(tutorial: Node, manager: Node) -> void:
	# A demonstração usa o VisibleOnScreenNotifier2D do carro.
	_key(KEY_D, true)
	for frame in 180:
		if tutorial.current_state != tutorial.State.WAITING_CAR:
			break
		await process_frame
	_key(KEY_D, false)
	_check(tutorial.current_state == tutorial.State.JUMP_STEP, "O carro visível dispara a instrução de salto")
	await _tap(KEY_W)
	for frame in 90:
		if tutorial.current_state == tutorial.State.DOUBLE_JUMP_STEP:
			break
		await process_frame
	_check(tutorial.current_state == tutorial.State.DOUBLE_JUMP_STEP, "O primeiro salto libera a instrução de pulo duplo")
	await _tap(KEY_W)
	for frame in 90:
		if tutorial.current_state == tutorial.State.DASH_STEP:
			break
		await process_frame
	_check(tutorial.current_state == tutorial.State.DASH_STEP, "O pulo duplo libera a instrução de dash")
	await _tap(KEY_SHIFT)
	_check(tutorial.current_state == tutorial.State.DASH_INFO and not manager.is_spawning(), "Executar dash exibe o popup antes dos spawns")
	await _tap(KEY_ENTER)
	await _frames(45)
	_check(tutorial.current_state == tutorial.State.FINISHED and manager.is_spawning(), "Concluir as instruções libera os spawns do Tutorial")


func _level_two_route() -> void:
	await _open(PHASE % 2)
	var level := current_scene
	var player := level.get_node("Player")
	await player.spawn.finished
	# Deixa o relógio e os spawns avançarem com o jogador fora do alcance dos inimigos.
	player.set_physics_process(false)
	player.collision_layer = 0
	level.sobrevivencia.desativar()
	player.position.y = -300.0
	var conveyor := level.get_node("Esteira")
	var route = conveyor.percurso
	var manager := level.get_node("CarSpawnManager")
	var first_car_distance := [0.0]
	manager.car_spawned.connect(func(_car: Node2D, _sequence: int, _position: int) -> void:
		first_car_distance[0] = route.distancia,
		CONNECT_ONE_SHOT
	)
	var first_stop := 0.0
	var second_stop := 0.0
	var final_distance := 0.0
	var original_duration: float = level.duracao_semaforo
	var route_seconds: float = route.ultima_parada / conveyor.CAR_SPEED + 2.0 * original_duration
	var frame_budget := ceili((route_seconds + level.duracao_reta_final + 10.0) * 60.0)
	for frame in frame_budget:
		if level.encerrada:
			break
		if level.em_batalha and level.indice_semaforo == 1 and first_stop == 0.0:
			first_stop = route.distancia
			_check(absf(level.restante - original_duration) < 0.05, "Primeiro semáforo recebe a duração completa")
		if level.em_batalha and level.indice_semaforo == 2 and second_stop == 0.0:
			second_stop = route.distancia
			_check(absf(level.restante - original_duration) < 0.05, "Segundo semáforo recebe a duração completa")
		if level.em_reta_final and final_distance == 0.0:
			final_distance = level.destino_final - second_stop
		if level.em_reta_final and route.distancia >= level.destino_final - 20.0:
			player.position.y = 610.0
		await process_frame
	_check(first_stop > 0.0 and second_stop > first_stop,
		"Percurso alcança os dois semáforos (distância %.2f/%.2f, sessão %d, vida %d, %.2f s restantes)"
		% [route.distancia, route.ultima_parada, level.indice_semaforo, player.health if is_instance_valid(player) else 0, level.restante])
	_check(absf(first_car_distance[0] - 2.0 * 520.0) < 20.0, "Primeiro carro conserva o atraso de dois segundos após o início da corrida")
	_check(level.encerrada and absf(final_distance - 15.0 * 520.0) < 0.1,
		"Reta final percorre a distância original até a escola (%.2f de %.2f px, percurso %.2f/%.2f)"
		% [final_distance, 15.0 * 520.0, route.distancia, level.destino_final])
	if not await _advance_results(3):
		return
	level = current_scene
	player = level.get_node("Player")
	await player.spawn.finished
	level.boss.take_damage(level.boss.health)
	for frame in 360:
		if level.has_node("ShurikenPickup"):
			break
		await process_frame
	_check(level.has_node("ShurikenPickup"), "Vitória da Fase 3 gera a recompensa de progressão")
	if not level.has_node("ShurikenPickup"):
		return
	player.global_position = level.get_node("ShurikenPickup").global_position
	if not await _advance_results(4):
		return
	level = current_scene
	player = level.get_node("Player")
	await _tap(KEY_ENTER)
	await player.spawn.finished
	level._concluir()
	await _advance_results(5)


func _advance_results(next_phase: int) -> bool:
	for frame in 500:
		if current_scene.has_node("Results"):
			break
		await process_frame
	var results := current_scene.get_node_or_null("Results")
	_check(results != null, "Resultados disponíveis na Fase %d" % (next_phase - 1))
	if results == null:
		return false
	results.get_node("%Continue").pressed.emit()
	await scene_changed
	await scene_changed
	var advanced := _entering_phase(next_phase)
	_check(advanced, "Resultados abrem a materialização da Fase %d" % next_phase)
	return advanced


func _entry_points() -> void:
	await _open(MENU)
	current_scene.get_node("Jogar").pressed.emit()
	await scene_changed
	_check(_entering_phase(1) and _saves.active_slot_id == 0, "Jogar abre a entrada do Tutorial em campanha temporária")
	await current_scene.get_node("Player").spawn.finished
	current_scene._concluir_fase()
	await _frames(105)
	await _tap(KEY_ENTER)
	await _advance_results(2)
	await _open(MENU)
	current_scene.get_node("Jogar").pressed.emit()
	await scene_changed
	await current_scene.get_node("Player").spawn.finished
	current_scene.get_node("Player").die()
	await _frames(45)
	await _tap(KEY_ENTER)
	_check(_entering_phase(1), "Tentar de Novo cria uma nova materialização")
	await _tap(KEY_ESCAPE)
	var previous: WeakRef = weakref(current_scene.get_node("Player"))
	current_scene.get_node("HUD/PauseMenu/Backdrop/Center/Panel/Options/MainMenu").pressed.emit()
	await scene_changed
	await _frames(65)
	_check(current_scene.scene_file_path == MENU and not paused and previous.get_ref() == null, "Voltar ao menu cancela a entrada pendente")

	_saves.select_slot(1)
	for phase in range(1, 6):
		_saves.complete_stage(phase, 0)
	_saves.on_stage_started(4)
	current_scene.get_node("CarregarJogo").pressed.emit()
	await scene_changed
	current_scene.get_node("CenterContainer/Slots").get_child(0).primary.pressed.emit()
	await scene_changed
	_check(_entering_phase(4) and _saves.active_slot_id == 1, "Carregar abre a materialização da fase gravada")
	await _tap(KEY_ENTER)
	var level := current_scene
	var player := level.get_node("Player")
	_check(player.spawn.in_progress and not level.popup_shuriken_aberto and not level.esteira.scrolling_enabled, "Fechar o popup cedo mantém a Fase 4 parada")
	await player.spawn.finished
	_check(level.esteira.scrolling_enabled and level.gerenciador_carros.is_spawning(), "A Fase 4 inicia quando a última condição é satisfeita")
	await _open(MENU)
	current_scene.get_node("Extras").pressed.emit()
	await scene_changed
	current_scene.get_node("CenterContainer/Opcoes/SelecionarFase").pressed.emit()
	await scene_changed
	current_scene.get_node("CenterContainer/Niveis/Nivel5").pressed.emit()
	await scene_changed
	_check(_entering_phase(5), "Extras abre a materialização da fase selecionada")


func _entering_phase(phase: int) -> bool:
	return current_scene.scene_file_path == PHASE % phase and current_scene.get_node("Player").spawn.in_progress


func _opacity(sprite: AnimatedSprite2D) -> float:
	if sprite.animation != &"Aparecendo":
		return sprite.modulate.a
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_image()
	var bounds := frame.get_used_rect()
	var peak := 0.0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			peak = maxf(peak, frame.get_pixel(x, y).a)
	return peak * sprite.modulate.a


func _capture_frame(phase: int, moment: String) -> void:
	await RenderingServer.frame_post_draw
	var name := "%s/fase-%d-crt-%d-%s.png" % [CAPTURES, phase, int(_crt.crt_enabled), moment]
	_check(root.get_texture().get_image().save_png(name) == OK, "Captura renderizada de " + name)


func _open(path: String) -> void:
	assert(change_scene_to_file(path) == OK)
	await scene_changed


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.pressed = pressed
	event.keycode = key
	event.physical_keycode = key
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	await _frames(2)
	_key(key, false)
	await _frames(2)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FALHA: " + description)
