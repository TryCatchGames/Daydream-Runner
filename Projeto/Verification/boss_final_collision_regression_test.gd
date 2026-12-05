extends SceneTree
## Executar com: Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/boss_final_collision_regression_test.gd

const BOSS_SCENE := preload("res://Scenes/Personagens/inimigo_bossfinal.tscn")
const PLAYER_SCENE := preload("res://Scenes/Personagens/player.tscn")
const FINAL_BATTLE_SCENE := preload("res://Scenes/Fases/FaseBatalha.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", message)


func _run() -> void:
	var final_battle := FINAL_BATTLE_SCENE.instantiate()
	var scene_player := final_battle.get_node("Player") as CharacterBody2D
	var scene_boss := final_battle.get_node("inimigo_bossfinal") as CharacterBody2D
	var scene_attack := scene_boss.get_node("AttackArea") as Area2D
	var scene_contact := scene_boss.get_node("ContactArea") as Area2D
	_check(
		scene_player.collision_layer == 4
		and (scene_boss.collision_mask & scene_player.collision_layer) == 0
		and (scene_player.collision_mask & scene_boss.collision_layer) == 0
		and scene_attack.collision_mask == 4
		and scene_contact.collision_mask == 4,
		"cena final separa a colisao fisica e preserva areas de dano/deteccao"
	)
	final_battle.free()

	var world := Node2D.new()
	root.add_child(world)
	var floor := StaticBody2D.new()
	floor.position = Vector2(300.0, 560.0)
	floor.collision_layer = 1
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(2000.0, 20.0)
	floor_shape.shape = floor_rect
	floor.add_child(floor_shape)
	world.add_child(floor)

	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = Vector2(600.0, 550.0)
	player.collision_layer = 4
	world.add_child(player)
	player.remove_from_group("player")
	player.audio_hurt.stream = null
	var player_sprite := player.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var powerups := player.get_node("PowerUps") as PlayerPowerUps

	var boss := BOSS_SCENE.instantiate() as InimigoBossFinal
	boss.position = Vector2(300.0, 364.5)
	boss.velocidade_caminhada = 0.0
	world.add_child(boss)
	for frame in 110:
		await process_frame
		if boss.state != InimigoBossFinal.State.START:
			break
	_check(boss.state == InimigoBossFinal.State.IDLE, "boss libera o combate depois de start")
	boss.set_physics_process(false)
	player.add_to_group("player")
	boss.attack_cooldown = 10.0
	_check(boss.collision_layer == 8 and boss.collision_mask == 1, "corpo do boss colide com o cenario e ignora o jogador")
	_check(
		(boss.collision_mask & player.collision_layer) == 0 and (player.collision_mask & boss.collision_layer) == 0,
		"camadas fisicas do boss e do jogador nao respondem entre si"
	)
	_check(boss.attack_area.collision_mask == 4 and boss.contact_area.collision_mask == 4, "hitboxes do boss detectam a camada corporal do jogador")
	_check(boss.contact_area.monitoring, "hitbox de contato e ativada no combate")
	player.position.x = boss.global_position.x + 150.0
	boss.attack_cooldown = 10.0
	boss._process_combat_movement(1.0 / 60.0)
	_check(boss.state == InimigoBossFinal.State.IDLE and is_zero_approx(boss.velocity.x), "boss interrompe a caminhada ao entrar no alcance, mesmo durante o intervalo")
	boss._set_facing(false)
	var attack_bottom := boss.attack_shape.global_position.y + 58.0 * absf(boss.attack_shape.global_scale.y) * 0.5
	var body_bottom := boss.body_collision.global_position.y + boss.tamanho_corpo_idle_fase1.y * absf(boss.body_collision.global_scale.y) * 0.5
	_check(attack_bottom >= body_bottom - 0.1, "hitbox ofensiva cobre os pes sem expandir alem do corpo")
	_check(boss._get_vertical_gap_to_player(player) <= boss.tolerancia_vertical_ataque, "detecao considera o jogador no chao pelo volume corporal")
	player.position.y = 450.0
	_check(boss._get_vertical_gap_to_player(player) <= boss.tolerancia_vertical_ataque, "detecao tambem considera o jogador no ar")
	player.position.y = 550.0

	var boss_x_before_contact := boss.global_position.x
	player.position = Vector2(350.0, 550.0)
	player_sprite.play("Idle")
	for frame in 4:
		await physics_frame
	_check(int(player.get("health")) == 5, "contato corporal causa 1 de dano ao jogador")
	_check(is_equal_approx(boss.global_position.x, boss_x_before_contact), "contato nao empurra nem desloca o boss")
	_check(float(player.get("damage_invulnerability_remaining")) > 0.0, "dano ativa a invulnerabilidade temporaria do jogador")
	boss._on_contact_area_body_entered(player)
	_check(int(player.get("health")) == 5, "contato continuo nao aplica dano repetido")
	powerups.activate_invincibility(2.0)
	boss._on_contact_area_body_entered(player)
	powerups.call("_defeat_on_contact", boss)
	_check(int(player.get("health")) == 5 and boss.health == 30, "Invencibilidade protege o jogador sem derrotar o chefe final")
	for frame in 12:
		await physics_frame
	_check(is_equal_approx(powerups.get("_contact_shape").scale.x, 1.1), "hitbox da Invencibilidade mantem escala estavel")
	powerups.activate_invincibility(0.0)
	player.position = Vector2(500.0, 550.0)
	for frame in 48:
		await physics_frame
	_check(is_zero_approx(float(player.get("damage_invulnerability_remaining"))), "invulnerabilidade termina apos seu intervalo")
	player.position = Vector2(350.0, 550.0)
	for frame in 4:
		await physics_frame
	_check(int(player.get("health")) == 4, "novo contato apos a invulnerabilidade causa dano normalmente")

	player.position = Vector2(500.0, 550.0)
	for frame in 48:
		await physics_frame
	player.set("damage_invulnerability_remaining", 0.0)
	player.set("attacking", true)
	player_sprite.play("Attack1Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.set("sword_hit_targets", {})
	player.get_node("SwordHitBox").set("monitoring", true)
	player.get_node("SwordHitBox/CollisionShape2D").set("disabled", true)
	player.call("_damage_enemy", boss)
	_check(boss.health == 29 and boss.animated_sprite.animation == &"hurt", "primeira espadada remove exatamente 1 HP e toca hurt")
	player.call("_damage_enemy", boss)
	_check(boss.health == 29, "a mesma espadada nao remove HP novamente")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 4
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.call("_damage_enemy", boss)
	_check(boss.health == 28 and boss.state == InimigoBossFinal.State.HURT, "segunda espadada consecutiva remove 1 HP sem reiniciar hurt")
	_check(boss.animated_sprite.frame == 4 and boss.damage_protection_timer > 0.0, "protecao do boss comeca depois de dois golpes e preserva o quadro de hurt")
	player.set("attacking", true)
	player_sprite.play("Attack1Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.call("_damage_enemy", boss)
	_check(boss.health == 28, "golpes durante o cooldown do boss nao reduzem a vida")
	boss.set_physics_process(true)
	for frame in 65:
		await physics_frame
	_check(is_zero_approx(boss.damage_protection_timer), "cooldown de protecao do boss termina")
	boss._on_animation_finished()
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.call("_damage_enemy", boss)
	_check(boss.health == 27 and boss.animated_sprite.animation == &"hurt", "boss volta a receber 1 HP de dano apos o cooldown")
	boss.set_physics_process(false)

	boss.health = 1
	boss.damage_protection_timer = 0.0
	boss.accepted_hits_before_protection = 0
	boss.take_damage(1, player)
	_check(boss.state == InimigoBossFinal.State.PHASE_TRANSITION and not boss.attack_area.monitoring, "transicao desativa ataques ofensivos")
	for frame in 2:
		await physics_frame
	_check(not boss.contact_area.monitoring, "transicao desativa dano por contato")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 48
	boss._on_animation_finished()
	await physics_frame
	await physics_frame
	_check(boss.phase == InimigoBossFinal.CombatPhase.FASE_2 and boss.health == 40, "segunda fase preserva seus 40 HP independentes")
	_check(boss.contact_area.monitoring and boss.collision_mask == 1, "contato e deteccao voltam sem colisao fisica na fase 2")
	player.set("damage_invulnerability_remaining", 0.0)
	player.position = Vector2(350.0, 550.0)
	for frame in 4:
		await physics_frame
	_check(int(player.get("health")) == 3, "contato corporal tambem causa 1 de dano na fase 2")
	player.position = Vector2(500.0, 550.0)
	player.set("attacking", true)
	player_sprite.play("Attack1Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.set("sword_hit_targets", {})
	player.call("_damage_enemy", boss)
	_check(boss.health == 39 and boss.animated_sprite.animation == &"hurt_fase2", "espadada na fase 2 remove exatamente 1 HP")
	player.call("_damage_enemy", boss)
	_check(boss.health == 39, "a mesma espadada na fase 2 conta uma vez")
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.call("_damage_enemy", boss)
	_check(boss.health == 38 and boss.animated_sprite.animation == &"hurt_fase2", "segundo golpe da fase 2 nao reinicia hurt_fase2")

	print("BOSS_FINAL_COLLISION: %d verificacoes, %d falhas" % [checks, failures])
	player.audio_hurt.stop()
	player.audio_slash.stop()
	world.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
