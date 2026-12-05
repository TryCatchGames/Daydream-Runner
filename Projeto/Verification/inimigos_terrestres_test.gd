extends Node2D

class DummyPlayer:
	extends CharacterBody2D
	signal health_changed(current_health: int, max_health: int)

	var damage_total := 0
	var health := 6
	var max_health := 6

	func _ready() -> void:
		add_to_group("player")
		collision_layer = 1
		collision_mask = 0
		var body := CollisionShape2D.new()
		body.name = "CollisionShape2D"
		var capsule := CapsuleShape2D.new()
		capsule.radius = 9.0
		capsule.height = 40.0
		body.shape = capsule
		body.position = Vector2(0.0, -20.0)
		add_child(body)

	func take_damage(amount: int, _attacker: Node2D = null) -> void:
		damage_total += amount

	func get_max_health() -> int:
		return max_health


var failures := 0
var checks := 0
var player: DummyPlayer
var fired_bones: Array[Area2D] = []
var bone_spawn_positions: Array[Vector2] = []
var enemy_death_signals := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_add_test_floor()
	player = DummyPlayer.new()
	player.position = Vector2(350.0, 300.0)
	player.scale = Vector2(2.4, 2.4)
	add_child(player)
	await _physics_frames(2)
	await _test_skeleton()
	await _test_demonio_machado()
	await _test_chupacu_and_bone()
	await _test_real_player_damage()
	await _test_ground_contact()
	await _test_wave_integration()
	print("INIMIGOS_TERRESTRES: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _add_test_floor() -> void:
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(0.0, 310.0)
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(3000.0, 20.0)
	shape.shape = rectangle
	floor_body.add_child(shape)
	add_child(floor_body)


func _test_skeleton() -> void:
	var scene := load("res://Scenes/Personagens/inimigo_Esqueleto.tscn") as PackedScene
	var skeleton := scene.instantiate() as CharacterBody2D
	skeleton.position = Vector2(300.0, 300.0)
	skeleton.set("attack_cooldown_timer", 10.0)
	add_child(skeleton)
	await _physics_frames(2)
	var sprite := skeleton.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var body_shape := skeleton.get_node("CollisionShape2D") as CollisionShape2D
	var attack_area := skeleton.get_node("AttackArea") as Area2D
	var attack_shape := skeleton.get_node("AttackArea/AttackShape") as CollisionShape2D
	_check(is_zero_approx(body_shape.position.x), "esqueleto mantém a colisão física centralizada")
	var right_offset := sprite.position.x
	skeleton.call("_set_facing_right", false)
	var left_offset := sprite.position.x
	_check(right_offset > 0.0 and left_offset < 0.0, "compensação do sprite espelha sem deslocar o corpo")
	_check(is_zero_approx(body_shape.position.x) and attack_shape.position.x < 0.0,
		"só a hitbox de ataque espelha ao virar")
	skeleton.call("_set_facing_right", true)
	skeleton.call("_start_attack")
	sprite.stop()
	sprite.frame = 6
	skeleton.call("_on_frame_changed")
	await _physics_frames(2)
	_check(attack_shape.disabled and not attack_area.monitoring, "hitbox permanece desligada antes do golpe")
	sprite.frame = 7
	skeleton.call("_on_frame_changed")
	await _physics_frames(2)
	_check(not attack_shape.disabled and attack_area.monitoring, "hitbox liga no primeiro frame ativo")
	skeleton.call("_check_overlapping_player")
	skeleton.call("_check_overlapping_player")
	_check(player.damage_total == int(skeleton.get("damage")), "ataque causa dano uma única vez por golpe")
	sprite.frame = 10
	skeleton.call("_on_frame_changed")
	await _physics_frames(2)
	_check(attack_shape.disabled and not attack_area.monitoring, "hitbox desliga após o golpe")
	skeleton.queue_free()
	await _physics_frames(2)


func _test_demonio_machado() -> void:
	player.damage_total = 0
	var scene := preload("res://Scenes/Personagens/inimigo_demonio_machado.tscn")
	var demonio := scene.instantiate() as CharacterBody2D
	demonio.position = Vector2(490.0, 300.0)
	add_child(demonio)
	var sprite := demonio.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var attack_area := demonio.get_node("AttackArea") as Area2D
	await _physics_frames(15)
	_check(demonio.is_on_floor() and demonio.position.x < 490.0 and sprite.flip_h,
		"demônio se aproxima do jogador pelo chão e vira para a esquerda")
	await _physics_frames(25)
	_check(sprite.animation == &"Attack" and not attack_area.monitoring and player.damage_total == 0,
		"primeiro golpe tem uma preparação sem dano")
	await _physics_frames(25)
	_check(player.damage_total == 1, "primeiro golpe acerta uma vez no impacto")
	await _physics_frames(35)
	_check(not attack_area.monitoring and player.damage_total == 1,
		"machado desativa a hitbox após o impacto e respeita a recarga")
	for _quadro in 150:
		if player.damage_total >= 2:
			break
		await get_tree().physics_frame
	_check(sprite.animation == &"Attack2" and player.damage_total == 2,
		"o golpe alternativo também acerta uma única vez")
	demonio.call("take_damage", 1, player)
	demonio.call("take_damage", int(demonio.get("health")), player)
	await _physics_frames(2)
	_check(sprite.animation == &"Dead" and not attack_area.monitoring and demonio.collision_layer == 0,
		"morte cancela o golpe e retira o demônio das colisões")
	await _physics_frames(36)
	_check(not is_instance_valid(demonio), "demônio é removido após a animação de morte")


func _test_chupacu_and_bone() -> void:
	player.damage_total = 0
	var scene := load("res://Scenes/Personagens/inimigo_chupacu.tscn") as PackedScene
	var chupacu := scene.instantiate() as CharacterBody2D
	chupacu.position = Vector2(200.0, 300.0)
	chupacu.set("shoot_cooldown", 3.0)
	chupacu.connect("projectile_fired", _on_projectile_fired)
	add_child(chupacu)
	await _physics_frames(40)
	_check(fired_bones.is_empty(), "Chupacu espera o frame de lançamento")
	for _quadro in 60:
		if not fired_bones.is_empty():
			break
		await get_tree().physics_frame
	_check(fired_bones.size() == 1, "Chupacu dispara no frame configurado")
	if fired_bones.is_empty():
		chupacu.queue_free()
		return
	var bone := fired_bones[0]
	var marker := chupacu.get_node("AnimatedSprite2D/PontoDisparo") as Marker2D
	_check(bone_spawn_positions[0].distance_to(marker.global_position) < 1.0,
		"osso nasce na posição global do PontoDisparo")
	_check(bone.get("direction").x > 0.9, "osso mira o centro do jogador no disparo")
	await _physics_frames(1)
	var bone_sprite := bone.get_node("AnimatedSprite2D") as AnimatedSprite2D
	_check(absf(bone_sprite.rotation) > 0.01, "osso gira durante o voo")
	await _physics_frames(30)
	_check(player.damage_total == 1, "osso aplica dano ao colidir com o jogador")
	_check(not is_instance_valid(bone), "osso desaparece depois da colisão")
	await _physics_frames(100)
	_check(fired_bones.size() == 1, "Chupacu respeita o tempo de recarga entre disparos")
	await _physics_frames(70)
	_check(fired_bones.size() >= 2, "Chupacu volta a disparar após a recarga")
	chupacu.queue_free()


func _test_wave_integration() -> void:
	var level_1 := (load("res://Scenes/Fases/Level_1.tscn") as PackedScene).instantiate()
	var tutorial_wave: Resource = level_1.get("semaforo_1")
	var second_wave: Resource = level_1.get("semaforo_2")
	var tutorial_paths := _enemy_scene_paths(tutorial_wave.get("inimigos"))
	var second_paths := _enemy_scene_paths(second_wave.get("inimigos"))
	_check(tutorial_paths.has("res://Scenes/Personagens/inimigoVoador.tscn"),
		"primeiro semáforo inclui o inimigo básico")
	_check(
		second_paths.has("res://Scenes/Personagens/inimigo_Esqueleto.tscn")
		and second_paths.has("res://Scenes/Personagens/inimigo_chupacu.tscn"),
		"segundo semáforo da Fase 1 inclui os dois inimigos terrestres"
	)
	level_1.free()

	var level_4 := (load("res://Scenes/Fases/Level_4.tscn") as PackedScene).instantiate()
	level_4.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(level_4)
	await _physics_frames(1)
	var waves: Array = [
		level_4.get("saida_da_escola"),
		level_4.get("avenida_comercial"),
		level_4.get("bairro_residencial"),
	]
	var skeleton_path := "res://Scenes/Personagens/inimigo_Esqueleto.tscn"
	var chupacu_path := "res://Scenes/Personagens/inimigo_chupacu.tscn"
	var wave_paths: Array[Array] = []
	for wave in waves:
		wave_paths.append(_enemy_scene_paths(wave.get("inimigos")))
	_check(wave_paths.all(func(paths: Array) -> bool: return paths.has(skeleton_path)),
		"esqueleto aparece nas três ondas da Fase 4")
	_check(wave_paths[0].has(chupacu_path) == false and wave_paths[1].has(chupacu_path)
		and wave_paths[2].has(chupacu_path), "Chupacu entra nas ondas intermediária e final da Fase 4")
	var trecho_teste = waves[1].duplicate()
	trecho_teste.inimigos = [load(skeleton_path)] as Array[PackedScene]
	level_4.set("trecho", trecho_teste)
	level_4.set("inimigo", 1)
	level_4.call("_repor_inimigo")
	var spawned_skeleton: Node2D = level_4.get_node("Inimigos").get_child(0)
	var level_player: Node2D = level_4.get_node("Player")
	var score_system: ScoreSystem = level_4.get_node("HUD/ScoreSystem")
	_check(is_equal_approx(spawned_skeleton.position.y, level_player.global_position.y),
		"spawner da Fase 4 posiciona o esqueleto no chão do jogador")
	_check(spawned_skeleton.is_in_group("inimigo") and spawned_skeleton.collision_layer == 2,
		"esqueleto integra o grupo e a camada de dano dos inimigos")
	spawned_skeleton.connect("died", _on_enemy_died)
	var score_before := score_system.get_score()
	spawned_skeleton.call("take_damage", 99, player)
	_check(spawned_skeleton.get("health") == 0 and enemy_death_signals == 1,
		"esqueleto morre e emite o sinal de morte")
	_check(score_system.get_score() > score_before,
		"morte do esqueleto contabiliza pontos na fase")
	var score_after_skeleton := score_system.get_score()
	spawned_skeleton.call("take_damage", 99, player)
	_check(score_system.get_score() == score_after_skeleton,
		"esqueleto não concede pontos novamente após morrer")
	trecho_teste.inimigos = [load(chupacu_path)] as Array[PackedScene]
	level_4.set("inimigo", 3)
	level_4.call("_repor_inimigo")
	var spawned_chupacu: Node2D = level_4.get_node("Inimigos").get_child(1)
	_check(is_equal_approx(spawned_chupacu.position.y, level_player.global_position.y),
		"spawner da Fase 4 posiciona o Chupacu no chão do jogador")
	spawned_chupacu.connect("died", _on_enemy_died)
	spawned_chupacu.call("take_damage", 99, player)
	_check(spawned_chupacu.get("health") == 0 and enemy_death_signals == 2,
		"Chupacu morre e emite o sinal de morte")
	trecho_teste = waves[2].duplicate()
	trecho_teste.inimigos = [load("res://Scenes/Personagens/inimigo_demonio_machado.tscn")] as Array[PackedScene]
	level_4.set("trecho", trecho_teste)
	level_4.set("inimigo", 4)
	level_4.call("_repor_inimigo")
	var demonio: Node2D = level_4.get_node("Inimigos").get_child(2)
	_check(demonio.scene_file_path == "res://Scenes/Personagens/inimigo_demonio_machado.tscn"
		and is_equal_approx(demonio.position.y, level_player.global_position.y),
		"demônio entra como inimigo terrestre no semáforo do bairro residencial")
	var score_before_demonio := score_system.get_score()
	demonio.call("take_damage", 99, player)
	var score_after_demonio := score_system.get_score()
	demonio.call("take_damage", 99, player)
	_check(score_after_demonio > score_before_demonio and score_system.get_score() == score_after_demonio,
		"Fase 4 contabiliza a derrota do demônio uma única vez")
	level_4.free()


func _test_real_player_damage() -> void:
	player.remove_from_group("player")
	var player_scene := load("res://Scenes/Personagens/player_kunai.tscn") as PackedScene
	var real_player := player_scene.instantiate() as CharacterBody2D
	real_player.position = Vector2(350.0, 300.0)
	real_player.scale = Vector2(2.4, 2.4)
	real_player.collision_layer = 4
	add_child(real_player)
	await _physics_frames(2)
	var health_before: int = real_player.get("health")
	var skeleton_scene := load("res://Scenes/Personagens/inimigo_Esqueleto.tscn") as PackedScene
	var skeleton := skeleton_scene.instantiate() as CharacterBody2D
	skeleton.position = Vector2(300.0, 300.0)
	add_child(skeleton)
	await _physics_frames(2)
	_check((skeleton.get_node("AttackArea") as Area2D).collision_mask == real_player.collision_layer,
		"hitbox do esqueleto acompanha a camada física ativa do jogador")
	skeleton.call("_start_attack")
	var skeleton_sprite := skeleton.get_node("AnimatedSprite2D") as AnimatedSprite2D
	skeleton_sprite.stop()
	skeleton_sprite.frame = skeleton.get("attack_hit_start_frame")
	skeleton.call("_on_frame_changed")
	await _physics_frames(3)
	_check(real_player.get("health") < health_before,
		"hitbox do esqueleto causa dano no jogador real do projeto")
	skeleton.queue_free()
	await _physics_frames(2)
	real_player.set("knockback_velocity", Vector2.ZERO)
	real_player.position = Vector2(350.0, 300.0)
	health_before = real_player.get("health")
	var bone_scene := load("res://Scenes/Outros/osso.tscn") as PackedScene
	var bone := bone_scene.instantiate() as Area2D
	var player_shape := real_player.get_node("CollisionShape2D") as CollisionShape2D
	var target := player_shape.global_position
	bone.call("configure_shot", target - Vector2(24.0, 0.0), target, 1.0)
	add_child(bone)
	_check(bone.collision_mask == real_player.collision_layer,
		"projétil Osso acompanha a camada física ativa do jogador")
	await _physics_frames(6)
	var health_after_bone: int = real_player.get("health")
	_check(health_after_bone < health_before,
		"projétil Osso causa dano no jogador real do projeto")
	_check(health_before - health_after_bone == 1 and not is_instance_valid(bone),
		"projétil Osso aplica dano uma vez e se destrói no acerto")

	real_player.set("knockback_velocity", Vector2.ZERO)
	real_player.position = Vector2(350.0, 300.0)
	real_player.set_physics_process(false)
	health_before = real_player.get("health")
	var chupacu_scene := load("res://Scenes/Personagens/inimigo_chupacu.tscn") as PackedScene
	var chupacu := chupacu_scene.instantiate() as CharacterBody2D
	chupacu.position = Vector2(200.0, 300.0)
	chupacu.connect("projectile_fired", _on_projectile_fired)
	add_child(chupacu)
	var disparos_antes := fired_bones.size()
	for _quadro in 180:
		if real_player.get("health") < health_before:
			break
		await get_tree().physics_frame
	_check(real_player.get("health") < health_before and fired_bones.size() > disparos_antes,
		"Chupacu dispara e causa dano no jogador real do projeto")
	chupacu.queue_free()
	real_player.queue_free()
	player.add_to_group("player")
	await _physics_frames(2)


func _test_ground_contact() -> void:
	var player_scenes: Array[PackedScene] = [
		preload("res://Scenes/Personagens/player_kunai.tscn"),
		preload("res://Scenes/Personagens/player.tscn"),
	]
	var enemy_scenes: Array[PackedScene] = [
		preload("res://Scenes/Personagens/inimigo_Esqueleto.tscn"),
		preload("res://Scenes/Personagens/inimigo_chupacu.tscn"),
		preload("res://Scenes/Personagens/inimigo_demonio_machado.tscn"),
	]
	for player_scene in player_scenes:
		var ninja := player_scene.instantiate() as CharacterBody2D
		ninja.position = Vector2(650, 300)
		add_child(ninja)
		ninja.set_physics_process(false)
		var powers := ninja.get_node("PowerUps") as PlayerPowerUps
		for enemy_scene in enemy_scenes:
			var enemy := enemy_scene.instantiate() as CharacterBody2D
			enemy.position = Vector2(490, 300)
			add_child(enemy)
			enemy.set_physics_process(false)
			var context := "%s com %s" % [enemy.name, player_scene.resource_path.get_file()]
			ninja.set("health", 6)
			await _physics_frames(3)
			_check(ninja.get("health") == 6, "sem dano fora do contato: " + context)
			ninja.position.x = 500
			await _physics_frames(8)
			_check(ninja.get("health") == 5 and ninja.get("knockback_velocity") != Vector2.ZERO,
				"um ponto de dano e recuo durante um contato contínuo: " + context)
			ninja.position.x = 650
			await _physics_frames(3)
			ninja.position.x = 500
			await _physics_frames(3)
			_check(ninja.get("health") == 4, "novo contato volta a causar dano: " + context)
			powers.activate_invincibility(1.0)
			await _physics_frames(3)
			_check(ninja.get("health") == 4 and enemy.get("health") == 0,
				"ativar Invencibilidade durante o contato derrota o inimigo: " + context)
			powers.clear_effects()
			ninja.position.x = 650
			await _physics_frames(3)
			ninja.position.x = 500
			await _physics_frames(3)
			_check(ninja.get("health") == 4, "corpo derrotado não causa dano: " + context)
			enemy.queue_free()
			ninja.position.x = 650
			await _physics_frames(2)
		ninja.queue_free()
		await _physics_frames(2)


func _enemy_scene_paths(scenes: Array) -> Array[String]:
	var paths: Array[String] = []
	for scene: PackedScene in scenes:
		paths.append(scene.resource_path)
	return paths


func _on_projectile_fired(projectile: Area2D) -> void:
	fired_bones.append(projectile)
	bone_spawn_positions.append(projectile.global_position)


func _on_enemy_died() -> void:
	enemy_death_signals += 1


func _physics_frames(count: int) -> void:
	for _index in count:
		await get_tree().physics_frame


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", description)
