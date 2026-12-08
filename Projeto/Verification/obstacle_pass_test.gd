extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/obstacle_pass_test.gd.

const PLAYER := preload("res://Scenes/Personagens/player.tscn")
const HUD := preload("res://Scenes/Menus/hud.tscn")
const CAR := preload("res://Scenes/Carros/carro_azul.tscn")
const HOLE := preload("res://Scenes/Outros/poste_caido.tscn")
const BUS := preload("res://Scenes/Carros/onibus_ufpel.tscn")
const SPAWNER := preload("res://Scenes/Spawners/CarSpawnManager.tscn")
const DOUBLE_POINTS := preload("res://Scenes/PowerUps/DoublePoints.tscn")
const ENEMY := preload("res://Scenes/Personagens/inimigoVoador.tscn")
const Conveyor := preload("res://Scripts/esteira.gd")
const Spawner := preload("res://Scripts/car_spawn_manager.gd")
const Player := preload("res://Scripts/player.gd")

var arena: Node2D
var road: Conveyor
var player: Player
var score: ScoreSystem
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var flags := OS.get_cmdline_user_args()
	if "--write-run-ranking" in flags or "--read-run-ranking" in flags:
		var isolated_dir := OS.get_environment("DAYDREAM_RANKING_TEST_USER_DIR").replace("\\", "/")
		if isolated_dir.is_empty() or isolated_dir != OS.get_user_data_dir():
			printerr("Configure DAYDREAM_RANKING_TEST_USER_DIR para testar arquivos isolados.")
			quit(2)
			return
	if "--read-run-ranking" in flags:
		verify_rankings_after_restart()
		quit(int(failures > 0))
		return
	if "--capture" not in flags and "--write-run-ranking" not in flags:
		await verify_scores()
		await verify_contacts()
		await verify_occurrences()
		await verify_motion()
		await verify_combinations()
		await verify_spawn()
		await verify_tutorial_traffic()
	await verify_campaign()
	print("OBSTACLE_PASS: %d verificações, %d falhas" % [checks, failures])
	quit(int(failures > 0))


func verify_scores() -> void:
	await mount()
	for example in [[HOLE, 15], [CAR, 50], [BUS, 100]]:
		for multiplier in [1, 2]:
			score.reset()
			teleport(Vector2(350, 360))
			var obstacle := spawn(example[0], 720.0)
			if multiplier == 2:
				player.get_node("PowerUps").activate_double_points(5.0)
			else:
				player.get_node("PowerUps").activate_double_points(0.0)
			await frames(1)
			teleport(Vector2(745, 360))
			if example[0] != HOLE:
				await frames(1)
				check(score.get_score() == 0, "veículo ainda sobreposto não pontua")
			teleport(Vector2(1060, 360))
			await frames(1)
			var expected: int = example[1] * multiplier
			check(score.get_score() == expected, "esquiva rende %d" % expected)
			check(arena.get_node("HUD/Score/Value").text == str(expected).pad_zeros(5), "placar mostra %d" % expected)
			var popup := false
			for child in arena.get_node("HUD").get_children():
				if child is Label and child.text == "+%d" % expected:
					popup = true
			check(popup, "feedback mostra +%d" % expected)
			obstacle.free()
			await frames(38)

	score.reset()
	teleport(Vector2(350, 360))
	var obstacle := spawn(BUS, 720.0)
	player.get_node("PowerUps").activate_double_points(0.05)
	await frames(6)
	teleport(Vector2(1060, 360))
	await frames(1)
	check(score.get_score() == 100, "expiração durante a passagem usa valor simples")
	defeat_enemy()
	check(score.get_score() == 200, "pontuação de combate continua em 100")
	player.get_node("PowerUps").activate_double_points(5.0)
	defeat_enemy()
	check(score.get_score() == 400, "combate mantém o Double Points")
	var victory := score.finish_victory(true)
	var leaderboard := load("res://Scripts/leaderboard.gd")
	var run_data = leaderboard.Run.from_victory("level_2", victory)
	check(run_data.score == 400 and victory.base_score == 400, "resultado de ranking inclui corrida e combate")
	obstacle.free()
	await unmount()


func defeat_enemy() -> void:
	var enemy := ENEMY.instantiate()
	arena.add_child(enemy)
	enemy.take_damage(2)
	enemy.take_damage(2)
	enemy.queue_free()


func verify_contacts() -> void:
	for protection in ["normal", "i-frames", "invencibilidade", "dash"]:
		await mount()
		var initial_health := player.health
		if protection == "i-frames":
			player.damage_invulnerability_duration = 5.0
			player.take_damage(1)
			initial_health -= 1
		elif protection == "invencibilidade":
			player.get_node("PowerUps").activate_invincibility(5.0)
		elif protection == "dash":
			player.start_dash()
			check(player.dashing, "dash real iniciado")
		teleport(Vector2(350, 614))
		var hole := spawn(HOLE, 700.0)
		await frames(1)
		teleport(Vector2(700, 614))
		await frames(4)
		teleport(Vector2(1000, 614))
		await frames(2)
		check(score.get_score() == 0, "%s invalida contato com buraco" % protection)
		check(player.health == initial_health - int(protection == "normal"), "%s preserva o comportamento do dano" % protection)
		hole.free()
		await unmount()

	await mount()
	for scene in [HOLE, CAR, BUS]:
		teleport(Vector2(350, 614))
		var obstacle := spawn(scene, 720.0)
		await frames(1)
		teleport(Vector2(1070, 614))
		await frames(1)
		check(score.get_score() == 0, "varredura detecta contato em um passo com " + scene.resource_path.get_file())
		obstacle.free()

	score.reset()
	teleport(Vector2(350, 360))
	player.get_node("PowerUps").activate_invincibility(3.0)
	player.start_dash()
	var safe_hole := spawn(HOLE, 700.0)
	await frames(1)
	teleport(Vector2(970, 360))
	await frames(1)
	check(score.get_score() == 15 and player.dashing, "dash sem contato premia durante invencibilidade")
	safe_hole.free()
	await unmount()


func verify_bus_impact() -> void:
	for shield in [false, true]:
		await mount(true)
		if shield:
			player.get_node("PowerUps").activate_invincibility(4.0)
		var bus := BUS.instantiate() as Node2D
		bus.position = Vector2(player.position.x + 610.0, 497.0)
		arena.add_child(bus)
		await frames(90)
		var expected_health := Player.MAX_HEALTH - int(not shield)
		check(player.health == expected_health and score.get_score() == 0,
			"impacto real da dianteira: vida %d e zero pontos" % expected_health)
		await unmount()


func verify_occurrences() -> void:
	await mount()
	teleport(Vector2(350, 360))
	var hole := spawn(HOLE, 700.0)
	await frames(1)
	teleport(Vector2(980, 360))
	await frames(1)
	teleport(Vector2(350, 360))
	await frames(1)
	teleport(Vector2(980, 360))
	await frames(1)
	check(score.get_score() == 15, "voltar e ultrapassar a mesma ocorrência pontua uma vez")
	teleport(Vector2(350, 360))
	hole.position.x = 720.0
	hole.get_node("ObstaclePass").begin_occurrence()
	teleport(Vector2(980, 360))
	await frames(1)
	check(score.get_score() == 30, "nova ocorrência explícita do mesmo nó pontua")
	hole.free()

	hole = spawn(HOLE, 720.0)
	teleport(Vector2(350, 360))
	await frames(1)
	teleport(Vector2(980, 360))
	await frames(1)
	check(score.get_score() == 30, "nascimento atrás do jogador não pontua")
	hole.free()

	teleport(Vector2(350, 360))
	hole = spawn(HOLE, 720.0)
	await frames(1)
	hole.queue_free()
	teleport(Vector2(980, 360))
	await frames(1)
	check(score.get_score() == 30, "remoção durante a travessia não pontua")

	teleport(Vector2(350, 360))
	hole = spawn(HOLE, 720.0)
	await frames(1)
	road.set_scrolling_enabled(false)
	teleport(Vector2(980, 360))
	await frames(2)
	road.set_scrolling_enabled(true)
	await frames(2)
	check(score.get_score() == 30, "parada da corrida encerra a ocorrência sem premiar")
	await unmount()

	await mount()
	check(score.get_score() == 0, "nova partida tem placar zerado")
	teleport(Vector2(350, 360))
	spawn(HOLE, 700.0)
	teleport(Vector2(950, 360))
	await frames(1)
	check(score.get_score() == 15, "nova partida pontua uma nova ocorrência")
	await unmount()


func verify_motion() -> void:
	await verify_bus_impact()
	await mount(true)
	var simple := await measure_apex(0)
	var double := await measure_apex(23)
	print("PHYSICS: simples %s, duplo %s" % [simple, double])
	check(simple.height > 100.0 and simple.height < 115.0, "mede o pulo simples com a cápsula real")
	check(double.height > 200.0, "mede o pulo duplo com a cápsula real")
	await unmount()

	for phase in [2, 4]:
		var speed := 700.0 if phase == 2 else 740.0
		var road_speed := 520.0 if phase == 2 else 600.0
		var successes := 0
		for second_jump in [18, 22, 26]:
			var valid_range: Array[int] = []
			for lead in [17, 20, 23, 26, 29, 32]:
				var x := 400.0 if second_jump == 18 else (690.0 if second_jump == 22 else 990.0)
				if await try_bus(speed, road_speed, x, lead, second_jump):
					successes += 1
					valid_range.append(lead)
			print("FASE %d / segundo pulo %d / antecedências válidas %s" % [phase, second_jump, valid_range])
		check(successes >= 9, "fase %d possui janela de vários quadros sem dash" % phase)
		check(not await try_bus(speed, road_speed, 560.0, 21, 0), "pulo simples não dá passagem limpa na fase %d" % phase)


func measure_apex(second_jump: int) -> Dictionary:
	var origin := feet()
	var max_height := 0.0
	var apex_frame := 0
	var landing_frame := 0
	Input.action_press(&"pular")
	for frame in range(1, 111):
		await frames(1)
		if frame == 2 or frame == second_jump + 2:
			Input.action_release(&"pular")
		if frame == second_jump:
			Input.action_press(&"pular")
		var height := origin - feet()
		if height > max_height:
			max_height = height
			apex_frame = frame
		if frame > 6 and player.is_on_floor():
			landing_frame = frame
			break
	return {"height": max_height, "apex_frame": apex_frame, "landing_frame": landing_frame}


func try_bus(speed: float, road_speed: float, x: float, lead: int, second_jump: int) -> bool:
	await mount(true, road_speed)
	Input.action_press(&"mover_tras")
	player.position.x = x
	await frames(3)
	var offset := 232.0 + 28.0
	var bus := BUS.instantiate() as Node2D
	bus.set("CAR_SPEED", speed)
	bus.position = Vector2(player.position.x + offset + (speed + Player.SPEED_RIGHT) * lead / 60.0, 497.0)
	arena.add_child(bus)
	Input.action_press(&"pular")
	var landed_on_bus := false
	for frame in range(1, 102):
		await frames(1)
		if frame == 2 or frame == second_jump + 2:
			Input.action_release(&"pular")
		if frame == second_jump:
			Input.action_press(&"pular")
		landed_on_bus = landed_on_bus or player._is_on_car()
	var success := score.get_score() == 100 and player.health == Player.MAX_HEALTH and not landed_on_bus
	await unmount()
	return success


func verify_combinations() -> void:
	const VEHICLE_SPEED := 740.0
	const ROAD_SPEED := 600.0
	const GAP := 780.0
	for pair in [[CAR, BUS], [BUS, CAR], [BUS, HOLE], [HOLE, BUS]]:
		await mount(true, ROAD_SPEED)
		var first := moving_obstacle(pair[0], 1320.0, VEHICLE_SPEED)
		var first_speed := ROAD_SPEED if first is Area2D else VEHICLE_SPEED
		var second_speed := ROAD_SPEED if pair[1] == HOLE else VEHICLE_SPEED
		var tail: float = first.get_node("ObstaclePass").get_world_bounds().end.x
		var right := float(root.get_visible_rect().size.x)
		var ratio := second_speed / first_speed
		var required := tail * ratio + maxf(0.0, right * (1.0 - ratio)) + GAP * second_speed / VEHICLE_SPEED
		var front_offset := 232.0 if pair[1] == BUS else (51.5 if pair[1] == HOLE else 170.0)
		var second := moving_obstacle(pair[1], required + front_offset, VEHICLE_SPEED)

		var targets := [first, second]
		var speeds := [first_speed, second_speed]
		var next := 0
		var jump_frame := -1
		for frame in 260:
			await frames(1)
			for obstacle in targets:
				if obstacle is Area2D:
					obstacle.position.x -= ROAD_SPEED / 60.0
			if frame == jump_frame + 2 or frame == jump_frame + 24:
				Input.action_release(&"pular")
			if next >= targets.size():
				break
			var target: Node2D = targets[next]
			var bounds: Rect2 = target.get_node("ObstaclePass").get_world_bounds()
			var player_bounds := player.collision.global_transform * player.collision.shape.get_rect()
			var is_bus := target.scene_file_path == BUS.resource_path
			var lead := 26 if is_bus else (13 if target is Area2D else 15)
			var gap := bounds.position.x - player_bounds.end.x
			if jump_frame < 0 and player.is_on_floor() and gap <= (speeds[next] + Player.SPEED_RIGHT) * lead / 60.0:
				Input.action_press(&"pular")
				jump_frame = frame
			elif is_bus and jump_frame >= 0 and frame == jump_frame + 22:
				Input.action_press(&"pular")
			if player_bounds.position.x > bounds.end.x:
				next += 1
				jump_frame = -1
		var expected := 115 if HOLE in pair else 150
		check(score.get_score() == expected and player.health == Player.MAX_HEALTH,
			"rota limpa para %s + %s (%d pontos, %d de vida)" % [
				pair[0].resource_path.get_file(), pair[1].resource_path.get_file(), score.get_score(), player.health])
		await unmount()


func moving_obstacle(scene: PackedScene, x: float, speed: float) -> Node2D:
	var obstacle := spawn(scene, x)
	if not obstacle is Area2D:
		obstacle.set("CAR_SPEED", speed)
	return obstacle


func verify_spawn() -> void:
	await mount()
	var manager := SPAWNER.instantiate() as Spawner
	manager.auto_start = false
	manager.bus_enabled = true
	manager.initial_additional_car_chance_percent = 0.0
	arena.add_child(manager)
	manager.rng.seed = 38891
	var cars := 0
	var buses := 0
	var cars_since := 3
	var valid := true
	for _index in 600:
		valid = valid and manager._spawn_sequence() == 1
		for child in arena.get_children():
			if child.scene_file_path == BUS.resource_path:
				valid = valid and cars_since >= 3
				cars_since = 0
				buses += 1
				child.free()
			elif child.is_in_group("car_platform"):
				cars += 1
				cars_since += 1
				child.free()
	check(valid and buses + cars == 600, "600 spawns mantêm continuidade e três carros entre ônibus")
	check(buses >= 30 and buses <= 70, "raridade observada (%d ônibus em 600 escolhas)" % buses)
	manager.bus_spawn_chance_percent = 100.0
	manager.bus_score_override = 120
	manager._cars_since_bus = 3
	var nearby_hole := spawn(HOLE, 1680.0)
	check(not manager._try_spawn_bus(arena), "buraco no corredor bloqueia a seleção do ônibus")
	nearby_hole.free()
	check(manager._try_spawn_bus(arena), "ônibus pode aparecer com o corredor livre")
	var active_bus := manager._active_bus
	check(active_bus.get("score_points") == 120, "fase pode sobrescrever a recompensa do ônibus")
	var hole := HOLE.instantiate() as Area2D
	hole.position = Vector2(1680, 598)
	check(not manager.can_spawn_road_hazard(hole, 520.0), "ônibus reserva o corredor contra buracos")
	hole.free()
	check(manager._spawn_sequence() == 1, "restrição mantém o spawn normal de carros")
	var following_car: Node2D = arena.get_child(arena.get_child_count() - 1)
	var bus_right: float = active_bus.position.x + manager._get_horizontal_collision_bounds(active_bus).y
	var car_left: float = following_car.position.x + manager._get_horizontal_collision_bounds(following_car).x
	check(car_left - bus_right >= manager.bus_safety_spacing - 0.01, "carro seguinte tem folga entre as bordas")
	var sprite := active_bus.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var marker := active_bus.get_node("ApproachHint/Marker") as Node2D
	var original_position: Vector2 = active_bus.position
	var first_frame := sprite.frame
	await frames(1)
	check(not marker.visible, "marcador lateral fica oculto na zona central")
	teleport(Vector2(1060, 614))
	await frames(4)
	check(marker.visible, "jogador adiantado vê o aviso antes da entrada da carroceria")
	check(active_bus.position.x < original_position.x and not sprite.flip_h, "ônibus se move para a esquerda")
	check(sprite.sprite_frames.get_frame_count(&"Andando") == 2 and sprite.sprite_frames.get_animation_speed(&"Andando") == 12.0
		and sprite.sprite_frames.get_animation_loop(&"Andando") and sprite.frame != first_frame, "animação em dois frames a 12 fps")
	paused = true
	var frozen_frame := sprite.frame
	var frozen_position: Vector2 = active_bus.position
	await frames(12)
	check(frozen_position == active_bus.position and frozen_frame == sprite.frame, "pausa congela movimento e animação")
	paused = false
	await unmount()


func verify_campaign() -> void:
	var write_ranking := "--write-run-ranking" in OS.get_cmdline_user_args()
	var leaderboard := load("res://Scripts/leaderboard.gd")
	for phase in [2, 4]:
		if write_ranking:
			var fixture = leaderboard.Run.new("level_%d" % phase, 50)
			check(fixture.register("OLD") == OK, "grava registro anterior isolado na fase %d" % phase)
		var path := "res://Scenes/Fases/Level_%d.tscn" % phase
		var level := (load(path) as PackedScene).instantiate()
		root.add_child(level)
		var manager: Spawner = level.get_node("CarSpawnManager")
		var runner: CharacterBody2D = level.get_node("Player")
		var system: ScoreSystem = level.get_node("HUD/ScoreSystem")
		if phase == 4:
			level.get_node("Interface/ShurikenPopup").call("_dismiss")
		check(manager.bus_enabled and manager.is_spawning(), "ônibus habilitado pelo spawner da fase %d" % phase)
		manager.stop_spawning()
		level.set("ate_obstaculo", 1000.0)
		level.set("ate_coleta", 1000.0)
		runner.position.x = 850.0 if phase == 4 else 530.0
		Input.action_press(&"mover_tras")
		for _frame in 220:
			if runner.is_on_floor():
				break
			await frames(1)
		check(runner.is_on_floor(), "jogador real da fase %d começa no chão" % phase)
		if phase == 4:
			var pickup := DOUBLE_POINTS.instantiate() as Area2D
			pickup.position = runner.collision.global_position
			level.get_node("Coletas").add_child(pickup)
			await frames(5)
			check(runner.get_node("PowerUps").double_points_remaining > 0.0, "coleta física do Double Points")
		manager.bus_spawn_chance_percent = 100.0
		manager.initial_spawn_delay = 0.0
		manager.start_spawning()
		manager.stop_spawning()
		var bus := manager._active_bus
		check(is_instance_valid(bus), "fase %d gera o ônibus no contêiner de tráfego" % phase)
		if bus != null:
			await play_campaign_bus(phase, bus, runner, system, manager.car_speed)
		Input.action_release(&"pular")
		Input.action_release(&"mover_tras")
		if "--capture" not in OS.get_cmdline_user_args():
			await verify_campaign_result(level, phase, write_ranking)
		level.queue_free()
		await frames(2)


func verify_tutorial_traffic() -> void:
	var level := (load("res://Scenes/Fases/Level_1.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var manager: Spawner = level.get_node("CarSpawnManager")
	var runner: CharacterBody2D = level.get_node("Player")
	var score_system: ScoreSystem = level.get_node("HUD/ScoreSystem")
	check(not manager.bus_enabled, "ônibus fica desabilitado no tutorial")
	level.get_node("TutorialManager").call("_finish_dash_tutorial")
	manager.stop_spawning()
	runner.animated_sprite.play(&"Aparecendo")
	runner.animated_sprite.pause()
	runner.position = Vector2(370, 390)
	var car := CAR.instantiate() as Node2D
	car.position = Vector2(740, 497)
	car.set("CAR_SPEED", 0.0)
	level.get_node("Trafego").add_child(car)
	await frames(2)
	runner.position = Vector2(1050, 390)
	await frames(2)
	check(score_system.get_score() == 50, "tráfego da Fase 1 pontua após o exercício guiado")
	level.queue_free()
	await frames(2)


func verify_campaign_result(level: Node, phase: int, write_ranking: bool) -> void:
	var expected := 400 if phase == 4 else 200
	level.call("_concluir")
	var results: Node
	for _frame in 230:
		results = level.get_node_or_null("Results")
		if results != null:
			break
		await frames(1)
	check(results != null, "fase %d abre a tela real de resultados" % phase)
	if results == null:
		return
	var run_data = results.get("_run")
	check(run_data.score == expected and root.get_node("SaveManager").last_completed_score == expected,
		"fase %d entrega %d pontos ao resultado e ranking" % [phase, expected])
	if write_ranking:
		check(run_data.register("BUS") == OK, "fase %d grava a pontuação de corrida no ranking" % phase)


func verify_rankings_after_restart() -> void:
	var save_manager := root.get_node("SaveManager")
	for phase in [2, 4]:
		var records: Array = save_manager.get_ranking(phase)
		var expected := 400 if phase == 4 else 200
		check(records.size() == 2 and records[0].initials == "BUS" and records[0].score == expected
			and records[1].initials == "OLD" and records[1].score == 50, "fase %d preserva ambos os registros após reiniciar" % phase)
	print("OBSTACLE_RANKING: %d verificações, %d falhas" % [checks, failures])


func play_campaign_bus(phase: int, bus: Node2D, runner: CharacterBody2D, system: ScoreSystem, speed: float) -> void:
	var jumped := false
	var jump_frame := 0
	var points_image := false
	var capture := "--capture" in OS.get_cmdline_user_args()
	var value := 200 if phase == 4 else 100
	var forward_speed: float = runner.get_script().get_script_constant_map()["SPEED_RIGHT"]
	for frame in 166:
		await frames(1)
		if not is_instance_valid(bus):
			break
		var gap: float = bus.position.x - 232.0 - runner.collision.global_position.x - 22.0
		if not jumped and gap < (speed + forward_speed) * 25.0 / 60.0:
			Input.action_press(&"pular")
			jumped = true
			jump_frame = frame
		if jumped and frame == jump_frame + 22:
			Input.action_press(&"pular")
		if jumped and frame in [jump_frame + 2, jump_frame + 24]:
			Input.action_release(&"pular")
		if capture and jumped and frame == jump_frame + 37:
			await save_capture("fase_%d_pulo.png" % phase)
		if capture and system.get_score() == value and not points_image:
			points_image = true
			if phase == 4:
				await save_capture("fase_4_double_points.png")
	check(jumped and runner.health == Player.MAX_HEALTH and system.get_score() == value,
		"fase %d: pulo duplo no ônibus real rende %d sem perder vida" % [phase, value])


func save_capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../docs/onibus")
	var error := root.get_texture().get_image().save_png(folder.path_join(filename))
	check(error == OK, "captura gravada: " + filename)


func spawn(scene: PackedScene, x: float) -> Node2D:
	var obstacle := scene.instantiate() as Node2D
	obstacle.position = Vector2(x, 598.0 if obstacle is Area2D else 497.0)
	if obstacle is Area2D:
		obstacle.body_entered.connect(func(body: Node2D) -> void:
			if body == player:
				player.take_damage(1, obstacle)
		)
	else:
		obstacle.set("CAR_SPEED", 0.0)
	arena.add_child(obstacle)
	return obstacle


func mount(move_player := false, speed := 520.0) -> void:
	arena = Node2D.new()
	root.add_child(arena)
	road = Conveyor.new()
	road.CAR_SPEED = speed
	var ground := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = WorldBoundaryShape2D.new()
	ground.position.y = 615.0
	ground.add_child(shape)
	road.add_child(ground)
	arena.add_child(road)
	player = PLAYER.instantiate() as Player
	player.position = Vector2(440, 610)
	player.scale = Vector2(2.4, 2.4)
	arena.add_child(player)
	arena.add_child(HUD.instantiate())
	score = arena.get_node("HUD/ScoreSystem")
	player.animated_sprite.play(&"Idle")
	if move_player:
		Input.action_press(&"mover_tras")
	await frames(6)
	if not move_player:
		player.animated_sprite.play(&"Aparecendo")
		player.animated_sprite.pause()


func unmount() -> void:
	Input.action_release(&"mover_tras")
	Input.action_release(&"pular")
	arena.queue_free()
	await frames(2)


func teleport(point: Vector2) -> void:
	player.global_position = point
	player.velocity = Vector2.ZERO


func feet() -> float:
	return (player.collision.global_transform * player.collision.shape.get_rect()).end.y


func frames(count: int) -> void:
	for _frame in count:
		await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", message)

