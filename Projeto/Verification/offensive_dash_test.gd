extends SceneTree
## Execute com --fixed-fps 60, APPDATA isolado e DAYDREAM_DASH_TEST_USER_DIR igual a user://.
## Use -- --capture com renderização para registrar o coletável e os indicadores na Fase 4.

const Trecho := preload("res://Scripts/trecho_volta.gd")
const PICKUP := Trecho.OFFENSIVE_DASH
const PHASE := "res://Scenes/Fases/Level_%d.tscn"
const PLAYER := preload("res://Scenes/Personagens/player.tscn")
const HUD := preload("res://Scenes/Menus/hud.tscn")
const CLOCK := preload("res://Scenes/PowerUps/ExtraTime.tscn")
const HEART := preload("res://Scenes/PowerUps/ExtraHeart.tscn")
const INVINCIBLE := preload("res://Scenes/PowerUps/Invincibility.tscn")
const POINTS := preload("res://Scenes/PowerUps/DoublePoints.tscn")
const SKELETON := preload("res://Scenes/Personagens/inimigo_Esqueleto.tscn")
const FLYER := preload("res://Scenes/Personagens/inimigoVoador.tscn")
const RANGED := preload("res://Scenes/Personagens/inimigo_chupacu.tscn")
const AXE := preload("res://Scenes/Personagens/inimigo_demonio_machado.tscn")
const BOSS := preload("res://Scenes/Personagens/boss1.tscn")
const CAR := preload("res://Scenes/Carros/carro_vermelho.tscn")
const CAPTURES := "res://.godot/dash-check"
const CARD := "HUD/Vitals/PowerUpStatus/OffensiveDash"

var settings := Trecho.PowerUpScript.offensive_dash_settings
var checks := 0
var failures := 0
var arena: Node2D
var player
var powers: PlayerPowerUps
var score: ScoreSystem


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_environment("DAYDREAM_DASH_TEST_USER_DIR").replace("\\", "/") != OS.get_user_data_dir():
		push_error("Use perfil isolado para testar o Dash Ofensivo.")
		quit(1)
		return
	root.get_node("CRTEffect").crt_enabled = false
	_test_weights()
	await _test_combat()
	await _test_stage_spawns()
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _capture_stage()
	print("DASH OFENSIVO: %d verificações, %d falhas" % [checks, failures])
	quit(int(failures > 0))


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: " + message)


func _sample(label: String, options: Array[PackedScene], expected: Array[float], eligible: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	var counts: Dictionary[PackedScene, int] = {}
	for draw in 10000:
		var item := Trecho.sortear_coleta(options, rng, eligible)
		counts[item] = counts.get(item, 0) + 1
	var printed: PackedStringArray = []
	var scenes := options.duplicate()
	if not scenes.has(PICKUP):
		scenes.append(PICKUP)
	for index in scenes.size():
		var total: int = counts.get(scenes[index], 0)
		printed.append("%s=%d" % [scenes[index].resource_path.get_file().get_basename(), total])
		_check(absf(total / 10000.0 - expected[index]) < 0.015, label + " dentro da proporção esperada")
		if is_zero_approx(expected[index]):
			_check(total == 0, label + " exclui completamente a cena inelegível")
	print("%s (10.000): %s" % [label, ", ".join(printed)])


func _test_weights() -> void:
	_check(settings.damage == 1 and settings.duration == 10.0, "Dano e duração padrão no recurso")
	_check(is_equal_approx(settings.spawn_weight_multiplier, 1.25), "Peso padrão no recurso")
	_sample("Semáforo Fase 2", [CLOCK], [4.0 / 9.0, 5.0 / 9.0], true)
	_sample("Semáforo Fase 4", [HEART, INVINCIBLE, POINTS], [4.0 / 17.0, 4.0 / 17.0, 4.0 / 17.0, 5.0 / 17.0], true)
	_sample("Corrida Fases 2/4", [HEART, INVINCIBLE, POINTS, PICKUP], [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0.0], false)
	settings.spawn_weight_multiplier = 1.5
	_sample("Semáforo Fase 4 com peso 1,50", [HEART, INVINCIBLE, POINTS], [2.0 / 9.0, 2.0 / 9.0, 2.0 / 9.0, 1.0 / 3.0], true)
	settings.spawn_weight_multiplier = 1.25


func _make_arena() -> void:
	arena = Node2D.new()
	root.add_child(arena)
	current_scene = arena
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(640, 570)
	arena.add_child(floor_body)
	_attach_rectangle(floor_body, Vector2(1280, 40))
	player = PLAYER.instantiate()
	player.position = Vector2(400, 530)
	arena.add_child(player)
	powers = player.get_node("PowerUps")
	var hud := HUD.instantiate()
	arena.add_child(hud)
	score = hud.get_node("ScoreSystem")
	await _frames(75)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _physics_frames(count: int) -> void:
	for frame in count:
		await physics_frame
	await process_frame


func _attach_rectangle(parent: CollisionObject2D, size: Vector2) -> void:
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collider.shape = rectangle
	parent.add_child(collider)


func _enemy(scene: PackedScene, position: Vector2):
	var enemy = scene.instantiate()
	enemy.position = position
	arena.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _dash(left: bool) -> Vector3:
	player.animated_sprite.flip_h = left
	var start: Vector2 = player.position
	var health: int = player.health
	player.start_dash()
	var duration_in_frames := 0
	var speed: float = player.velocity.x
	while player.dashing and duration_in_frames < 60:
		player.take_damage(1)
		await process_frame
		duration_in_frames += 1
	_check(player.health == health and not player.dashing, "Dash termina e mantém a imunidade")
	_check(player.dash_cooldown_timer >= player.DASH_COOLDOWN - 0.04, "Cooldown inicia pelo caminho normal")
	return Vector3(player.position.x - start.x, duration_in_frames, speed)


func _collect_at_player() -> void:
	var pickup := PICKUP.instantiate() as Area2D
	pickup.position = player.get_node("CollisionShape2D").global_position
	arena.add_child(pickup)
	await _physics_frames(3)
	_check(not is_instance_valid(pickup), "Coleta por sobreposição de Area2D na cena real")


func _test_combat() -> void:
	await _make_arena()
	_check(player.is_on_floor(), "Controle inicial no chão")
	var start: Vector2 = player.position
	var enemy = _enemy(SKELETON, start + Vector2(70, 0))
	var original_health: float = enemy.health
	await _physics_frames(2)
	var normal := await _dash(false)
	await _frames(38)
	_check(enemy.health == original_health and normal.x > 90.0, "Dash normal atravessa sem dano")

	player.position = start
	await _physics_frames(2)
	await _collect_at_player()
	_check(powers.offensive_dash_remaining > 9.8, "Coleta ativa os 10 segundos")
	var card := arena.get_node(CARD) as PowerUpCard
	_check(card.visible and card.get_node("Row/Data/Heading/Time").text == "10s", "HUD mostra o tempo real")
	var regular := await _dash(false)
	_check(normal.is_equal_approx(regular), "Dash no chão preserva velocidade, duração e distância")
	_check(enemy.health == original_health - 1.0, "Um único acerto durante vários passos de sobreposição")
	await _frames(38)
	var inverse := await _dash(true)
	_check(inverse.x < -90 and enemy.health == 0.0, "Novo dash para a esquerda causa novo acerto")
	await _frames(37)
	_check(score.get_score() > 0, "Morte pelo dash dá a pontuação de combate")

	player.position = Vector2(590, 325)
	var flyer = _enemy(FLYER, Vector2(570, 309))
	var shooter = _enemy(RANGED, Vector2(510, 325))
	var axe = _enemy(AXE, Vector2(465, 325))
	var flying_health: float = flyer.health
	var ranged_health: float = shooter.health
	var axe_health: float = axe.health
	for index in 2:
		var receiver := Area2D.new()
		receiver.collision_layer = 2
		receiver.collision_mask = 0
		receiver.add_to_group("enemy_damage_receiver")
		flyer.add_child(receiver)
		_attach_rectangle(receiver, Vector2(38, 38))
	await _dash(true)
	_check(flyer.health == flying_health - 1.0, "Sobreposição inicial e receptores múltiplos deduplicados")
	_check(shooter.health == ranged_health - 1.0 and axe.health == axe_health - 1.0, "Dash aéreo acerta vários tipos")
	await _frames(38)

	player.position = Vector2(760, 330)
	player.DASH_SPEED_LEFT = 4200.0
	var thin = _enemy(SKELETON, Vector2(725, 312))
	var thin_shape := RectangleShape2D.new()
	thin_shape.size = Vector2(2, 28)
	thin.body_shape.shape = thin_shape
	thin.body_shape.position = Vector2.ZERO
	var thin_health: float = thin.health
	player.animated_sprite.flip_h = true
	player.start_dash()
	await _physics_frames(1)
	_check(player.position.x < 710 and thin.health == thin_health - 1.0, "Varredura acerta entre as duas posições")
	player.finish_dash()
	player.DASH_SPEED_LEFT = 850.0
	await _frames(38)

	var remaining := powers.offensive_dash_remaining
	paused = true
	await _frames(20)
	_check(powers.offensive_dash_remaining == remaining, "Pausa congela o contador compartilhado")
	paused = false
	await _physics_frames(3)
	_check(powers.offensive_dash_remaining < remaining, "Duração volta na retomada")

	player.position = Vector2(400, 430)
	var before_pickup = _enemy(FLYER, Vector2(426, 413))
	var after_pickup = _enemy(FLYER, Vector2(539, 413))
	var before_health: float = before_pickup.health
	var after_health: float = after_pickup.health
	powers.clear_effects()
	player.animated_sprite.flip_h = false
	player.start_dash()
	await _physics_frames(8)
	await _collect_at_player()
	_check(player.dashing, "Coleta física durante a execução do dash")
	await _frames(28)
	_check(before_pickup.health == before_health and after_pickup.health == after_health - 1.0, "Coleta afeta somente o deslocamento restante")
	await _frames(35)

	player.position = Vector2(720, 450)
	var after_expiration = _enemy(FLYER, Vector2(820, 431))
	var expire_health: float = after_expiration.health
	powers.activate_offensive_dash(0.03, 1)
	player.start_dash()
	await _physics_frames(4)
	_check(player.dashing and powers.offensive_dash_remaining == 0.0, "Efeito expira dentro do dash sem encerrá-lo")
	await _frames(30)
	_check(after_expiration.health == expire_health and not card.visible, "Após expirar, sem dano e com saída da carta")
	await _frames(35)

	player.position = Vector2(650, 430)
	settings.damage = 2
	await _collect_at_player()
	settings.damage = 1
	var boss = _enemy(BOSS, Vector2(705, 431))
	var boss_health: float = boss.health
	boss._damage_immunity_remaining = 1.0
	await _dash(false)
	_check(boss.health == boss_health, "Boss mantém sua janela de imunidade")
	await _frames(38)
	boss._damage_immunity_remaining = 0.0
	player.position.y = 430.0
	await _dash(true)
	_check(boss.health == boss_health - 2.0, "Dano configurado e respeitando a abertura do boss (%s → %s)" % [boss_health, boss.health])
	await _frames(38)
	for previous_enemy in get_nodes_in_group(&"inimigo"):
		previous_enemy.queue_free()
	await _frames(2)
	await _test_vehicle()

	player.position = Vector2(390, 430)
	var target = _enemy(SKELETON, Vector2(452, 431))
	for dodge in 5:
		score.award(&"obstacle_cleared", 50)
	var points_before := score.get_score()
	var combo_before := score.get_current_combo()
	var earned: Array[int] = []
	score.points_awarded.connect(func(source: StringName, amount: int, _total: int):
		if source == &"enemy_defeated":
			earned.append(amount)
	)
	var remaining_before_renewal := powers.offensive_dash_remaining
	await _collect_at_player()
	_check(powers.offensive_dash_remaining > remaining_before_renewal and powers.offensive_dash_remaining <= 10.0, "Renovação sem acumular tempo")
	powers.activate_invincibility(10.0)
	powers.activate_double_points(10.0)
	await _frames(2)
	await _dash(false)
	_check(earned.size() == 1 and score.get_score() - points_before == earned[0] and target.health == 0.0, "Coexistência concede uma derrota e um evento de score (%s, %d, %s)" % [earned, score.get_score() - points_before, target.health])
	_check(score.get_current_combo() == combo_before and combo_before == 5, "Eliminação preserva o combo de esquivas")
	_check(earned.size() == 1 and earned[0] == score.sources[0].points * 2, "Double Points dobra o valor de combate")
	player.die()
	_check(powers.offensive_dash_remaining == 0.0 and powers.invincibility_remaining == 0.0, "Morte limpa os efeitos")
	arena.queue_free()
	await _frames(2)


func _test_vehicle() -> void:
	var car := CAR.instantiate() as Node2D
	car.position = Vector2(530, 445)
	arena.add_child(car)
	player.position = Vector2(330, 531)
	var points := score.get_score()
	await _physics_frames(2)
	var travel := await _dash(false)
	_check(travel.x < 48 and is_instance_valid(car), "Dash Ofensivo continua barrado pela carroceria")
	_check(score.get_score() == points, "Contato com o carro não concede pontos nem esquiva")
	car.queue_free()
	await _frames(38)


func _test_stage_spawns() -> void:
	var saves := root.get_node("SaveManager")
	saves.start_temporary_campaign()
	for phase in range(1, 6):
		if phase == 4:
			saves.complete_stage(3, 0)
		change_scene_to_file(PHASE % phase)
		await scene_changed
		var stage := current_scene
		var stage_player = stage.get_node("Player")
		var stage_powers := stage_player.get_node("PowerUps") as PlayerPowerUps
		_check(stage_powers.offensive_dash_remaining == 0.0, "Fase %d começa sem carregar o efeito anterior" % phase)
		_check(stage.find_children("OffensiveDash", "Area2D", true, false).is_empty(), "Fase %d começa sem o item" % phase)
		if phase not in [2, 4]:
			await _frames(110)
			_check(stage.find_children("OffensiveDash", "Area2D", true, false).is_empty(), "Fase %d exclui o item" % phase)
			continue
		var coletas := stage.get_node("Coletas")
		var weight: float = settings.spawn_weight_multiplier
		settings.spawn_weight_multiplier = 1000000.0
		if phase == 2:
			stage._criar_coleta_de_semaforo()
		else:
			stage._criar_coleta()
		_check(coletas.get_child_count() == 0, "Fase %d sem coleta durante a entrada" % phase)
		await _frames(75)
		if phase == 4:
			stage._ao_fechar_popup_shuriken()
		stage.set_physics_process(false)
		stage.rng.seed = 20261208
		if phase == 2:
			stage._criar_coleta_de_corrida()
		else:
			stage.restante = 8.0
			stage._criar_coleta()
		_check(coletas.get_child_count() == 1 and coletas.get_child(0).scene_file_path != PICKUP.resource_path, "Fase %d sorteia os itens da corrida" % phase)
		stage._ao_chegar_na_esquina(stage.percurso.paradas[0], true)
		await _frames(2)
		_check(coletas.get_child_count() == 0, "Fase %d limpa a coleta anterior ao entrar no semáforo" % phase)
		if phase == 2:
			stage.decorrido_no_semaforo = stage.tempo_ate_coleta_de_tempo - 0.25
			stage._processar_semaforo(0.1)
			_check(coletas.get_child_count() == 0, "Fase 2 aguarda a oferta já programada")
			stage._processar_semaforo(0.2)
			stage._processar_semaforo(0.2)
		else:
			stage._physics_process(3.4)
			_check(coletas.get_child_count() == 0, "Fase 4 aguarda o intervalo original")
			stage._physics_process(0.2)
		_check(coletas.get_child_count() == 1 and coletas.get_child(0).scene_file_path == PICKUP.resource_path, "Fase %d gera o Dash na oferta existente" % phase)
		if phase == 4:
			_check(is_equal_approx(stage.ate_coleta, stage.trecho.intervalo_coleta), "Fase 4 conserva o intervalo após sortear o Dash")
			stage_powers.activate_offensive_dash(10.0, 1)
		else:
			await _test_level_two_combat(stage, stage_player, stage_powers)
		stage.restante = 0.2
		if phase == 2:
			stage._processar_semaforo(0.25)
			stage._criar_coleta_de_semaforo()
		else:
			stage.ate_coleta = 0.0
			stage._physics_process(0.25)
		await _frames(2)
		_check(not stage.em_batalha and coletas.get_child_count() == 0, "Fase %d limpa a oferta e não gera após o semáforo" % phase)
		_check(stage_powers.offensive_dash_remaining > 9.0, "Fase %d preserva o efeito coletado ao retomar a corrida" % phase)

		for index in range(1, stage.percurso.paradas.size()):
			stage._ao_chegar_na_esquina(stage.percurso.paradas[index], true)
			if phase == 2:
				stage.decorrido_no_semaforo = stage.tempo_ate_coleta_de_tempo
				stage._processar_semaforo(0.1)
			else:
				stage._physics_process(3.6)
			_check(coletas.get_child_count() == 1 and coletas.get_child(0).scene_file_path == PICKUP.resource_path,
				"Fase %d: semáforo %d também oferece o Dash" % [phase, index + 1])
			stage.restante = 0.2
			if phase == 2:
				stage._processar_semaforo(0.25)
			else:
				stage._physics_process(0.25)
			await _frames(2)

		if phase == 2:
			stage._criar_coleta_de_corrida()
		else:
			stage.restante = 8.0
			stage._criar_coleta()
		_check(coletas.get_child_count() == 1 and coletas.get_child(0).scene_file_path != PICKUP.resource_path, "Fase %d exclui Dash na reta final" % phase)
		settings.spawn_weight_multiplier = weight
		if phase == 2:
			reload_current_scene()
			await scene_changed
			_check(current_scene.get_node("Player/PowerUps").offensive_dash_remaining == 0.0, "Reinício da fase limpa o efeito")
			stage = current_scene
			await _frames(75)
			stage.set_physics_process(false)
			stage._ao_chegar_na_esquina(stage.percurso.paradas[0], true)
			stage.restante = 4.0
			stage._criar_coleta_de_semaforo()
			_check(stage.coletas.get_child_count() == 1 and stage.coletas.get_child(0).scene_file_path == CLOCK.resource_path,
				"Oferta tardia da Fase 2 mantém o relógio elegível")
	saves.end_temporary_campaign()
	change_scene_to_file("res://Scenes/Menus/menu_principal.tscn")
	await scene_changed
	_check(get_first_node_in_group("player") == null, "Retorno ao menu remove o jogador e seu efeito")


func _test_level_two_combat(stage: Node, stage_player: Node2D, stage_powers: PlayerPowerUps) -> void:
	var pickup := stage.coletas.get_child(0) as Node2D
	stage_player.position = pickup.position + Vector2(0, 20)
	await _physics_frames(4)
	_check(stage_powers.offensive_dash_remaining > 9.8, "Coleta do Dash funciona no jogador da Fase 2")
	var enemy := SKELETON.instantiate() as Node2D
	enemy.position = stage_player.position + Vector2(50, 0)
	stage.inimigos.add_child(enemy)
	enemy.set_physics_process(false)
	var original_health: float = enemy.get("health")
	stage_player.animated_sprite.flip_h = false
	stage_player.start_dash()
	await _physics_frames(10)
	_check(float(enemy.get("health")) == original_health - 1.0 and stage_player.position.x > enemy.position.x,
		"O controlador da kunai na Fase 2 atravessa e causa um acerto")


func _capture_stage() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURES))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	change_scene_to_file(PHASE % 4)
	await scene_changed
	await _frames(75)
	var stage := current_scene
	stage._ao_fechar_popup_shuriken()
	stage._ao_chegar_na_esquina(stage.percurso.paradas[0], true)
	await _frames(2)
	_check(stage.em_batalha, "Captura durante o semáforo real da Fase 4")
	var weight: float = settings.spawn_weight_multiplier
	settings.spawn_weight_multiplier = 1000000.0
	stage._criar_coleta()
	settings.spawn_weight_multiplier = weight
	await _frames(10)
	var item: Node2D = stage.coletas.get_child(0)
	_check(item.scene_file_path == PICKUP.resource_path, "Captura mostra o coletável sorteado no semáforo")
	var phase_player = stage.get_node("Player")
	for item_scene in [HEART, CLOCK, INVINCIBLE, POINTS]:
		var reference := (item_scene as PackedScene).instantiate() as Node2D
		reference.position = Vector2(400 + 105 * stage.coletas.get_child_count(), 442)
		stage.coletas.add_child(reference)
	await _frames(10)
	await _save_frame("dash-coletavel")
	for reference in stage.coletas.get_children():
		if reference != item:
			reference.queue_free()
	phase_player.position = item.position + Vector2(0, 20)
	await _frames(10)
	var stage_powers := phase_player.get_node("PowerUps") as PlayerPowerUps
	_check(stage_powers.offensive_dash_remaining > 0.0, "Captura do HUD após a coleta física")
	var visual_start: Vector2 = phase_player.position
	phase_player.animated_sprite.flip_h = true
	stage_powers.clear_effects()
	await _frames(13)
	phase_player.position = visual_start
	phase_player.start_dash()
	await _frames(7)
	await _save_frame("dash-normal")
	await _frames(55)
	stage_powers.activate_offensive_dash(10.0, 1)
	stage_powers.activate_invincibility(10.0)
	stage_powers.activate_double_points(10.0)
	await _frames(14)
	phase_player.position = visual_start
	phase_player.animated_sprite.flip_h = true
	phase_player.start_dash()
	await _frames(7)
	await _save_frame("dash-hud")
	root.get_node("CRTEffect").crt_enabled = true
	await _frames(2)
	await _save_frame("dash-hud-crt")


func _save_frame(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [CAPTURES, file])
