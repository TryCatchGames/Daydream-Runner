extends SceneTree
## Executar com --headless --fixed-fps 60.

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_contact(0, 1.0)
	await _test_contact(0, -1.0)
	await _test_contact(0, 0.0)
	await _test_contact(1, 0.0, true, true)
	await _test_contact(2, 0.0)
	await _test_contact(0, 0.0, false)
	print("INVENCIBILIDADE NA FASE 4: %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_contact(stop_index: int, direction: float, invincible := true, double_points := false) -> void:
	const DEMON_SCENE := preload("res://Scenes/Personagens/inimigo_demonio_machado.tscn")
	const INVINCIBILITY_SCENE := preload("res://Scenes/PowerUps/Invincibility.tscn")
	var context := "semáforo %d" % (stop_index + 1)
	var level = (load("res://Scenes/Fases/Level_4.tscn") as PackedScene).instantiate()
	root.add_child(level)
	level.ciclos_concluidos = stop_index
	level.popup_shuriken.call("_dismiss")
	level._ao_chegar_na_esquina(level.percurso.paradas[stop_index], true)
	level.ate_inimigo = 100.0
	await _physics_frames(75)
	level.ate_inimigo = 0.0
	var demon_index: int = level.trecho.inimigos.find(DEMON_SCENE)
	_check(demon_index >= 0, context + ": encontro inclui o demônio do machado")
	if demon_index < 0:
		level.free()
		return
	for seed_value in range(64):
		level.rng.seed = seed_value
		if level.rng.randi_range(0, level.trecho.inimigos.size() - 1) == demon_index:
			level.rng.seed = seed_value
			break
	await _physics_frames(2)
	var demon = level.inimigos.get_child(0) if level.inimigos.get_child_count() > 0 else null
	var spawned_demon: bool = demon != null and demon.scene_file_path == DEMON_SCENE.resource_path
	_check(spawned_demon, context + ": spawner sorteia o demônio")
	if not spawned_demon:
		level.free()
		return
	var ninja: CharacterBody2D = level.player
	var axe_contact := is_zero_approx(direction)
	var enemy_distance := 76.0 if axe_contact else 155.0 * direction
	demon.global_position = ninja.global_position + Vector2(enemy_distance, 0.0)
	if invincible:
		var invincibility := INVINCIBILITY_SCENE.instantiate() as Area2D
		invincibility.position = ninja.get_node("CollisionShape2D").global_position
		level.coletas.add_child(invincibility)
	await _physics_frames(4)
	var powers := ninja.get_node("PowerUps") as PlayerPowerUps
	_check(powers.is_invincible() == invincible and demon.health == demon.max_health,
		context + ": efeito esperado antes do contato e demônio ainda vivo")
	if double_points:
		powers.activate_double_points(5.0)
	var health_before: int = ninja.get("health")
	var score_before: int = level.score.get_score()
	var death_count: Array[int] = []
	demon.died.connect(func() -> void: death_count.append(1))
	if axe_contact:
		await _physics_frames(48)
		_check(demon._hit_targets.has(ninja.get_instance_id()), context + ": machado atinge o Ninjinha")
		var sensor: CollisionShape2D = powers.get("_contact_shape")
		var enemy_body := demon.get_node("CollisionShape2D") as CollisionShape2D
		_check(not sensor.shape.collide(sensor.global_transform, enemy_body.shape, enemy_body.global_transform),
			context + ": machado alcança o jogador enquanto o corpo fica fora do sensor")
	else:
		var action := &"mover_tras" if direction > 0.0 else &"mover_frente"
		Input.action_press(action)
		await _physics_frames(28)
		Input.action_release(action)
	var earned: int = level.score.get_score() - score_before
	if invincible:
		_check(death_count.size() == 1 and ninja.get("health") == health_before,
			context + ": o contato com %s derrota o demônio e preserva a vida do Ninjinha"
			% ("o machado ativo" if axe_contact else "o corpo"))
		_check(earned == (200 if double_points else 100),
			context + ": pontos de uma única derrota")
	else:
		_check(demon.health == demon.max_health and death_count.is_empty() and earned == 0
			and ninja.get("health") == health_before - int(demon.damage),
			context + ": sem Invencibilidade, o machado causa dano normalmente")
	level.free()


func _physics_frames(count: int) -> void:
	for _index in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", description)
