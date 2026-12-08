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
	var scene_attack := scene_boss.get_node("AnimatedSprite2D/AttackArea") as Area2D
	var scene_contact := scene_boss.get_node("ContactArea") as Area2D
	_check(
		is_equal_approx((scene_boss.get("deslocamento_explosao") as Vector2).y, -66.0),
		"FaseBatalha carrega o deslocamento vertical da explosao em -66"
	)
	_check(scene_player.collision_layer == 4 and scene_player.collision_mask == 11, "jogador mantem as camadas configuradas na cena final")
	_check(scene_boss.collision_layer == 8, "boss mantem sua camada de colisao na cena final")
	_check(
		(scene_boss.collision_mask & scene_player.collision_layer) == 0,
		"boss ignora colisao fisica com a camada do jogador"
	)
	_check(
		(scene_player.collision_mask & scene_boss.collision_layer) != 0,
		"jogador detecta a barreira fisica do boss sem empurra-lo"
	)
	_check(scene_attack.collision_mask == 4 and scene_contact.collision_mask == 4, "areas do boss detectam a camada corporal do jogador")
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
	player.collision_mask = 27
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
		(boss.collision_mask & player.collision_layer) == 0 and (player.collision_mask & boss.collision_layer) != 0,
		"jogador detecta a barreira do boss e boss ignora a camada do jogador"
	)
	_check(boss.attack_area.collision_mask == 4 and boss.contact_area.collision_mask == 4, "hitboxes do boss detectam a camada corporal do jogador")
	_check(boss.contact_area.monitoring, "hitbox de contato e ativada no combate")
	var visual_animations: Array[StringName] = [
		&"start", &"idle", &"walk", &"attack", &"attack2", &"morte",
		&"idle_fase2", &"walk_fase2", &"attack_fase2", &"attack2_fase2",
		&"morte_fase2", &"runattack_fase2"
	]
	for look_left in [false, true]:
		boss._set_facing(look_left)
		var idle_anchor := boss._get_unshifted_frame_foot_anchor(&"idle", 0)
		for animation_name in visual_animations:
			boss.animated_sprite.play(animation_name)
			boss.animated_sprite.pause()
			boss.animated_sprite.frame = 0
			boss._align_sprite_animation_anchor()
			_check(
				boss._get_frame_foot_anchor().distance_to(idle_anchor) < 0.1,
				"origem visual de %s alinha com idle olhando para %s" % [animation_name, "esquerda" if look_left else "direita"]
			)
			if animation_name in [&"attack", &"attack2", &"attack_fase2", &"attack2_fase2"]:
				var calibrated_offset := boss.animated_sprite.offset
				boss.animated_sprite.frame = 1
				_check(
					boss.animated_sprite.offset == calibrated_offset,
					"offset de %s permanece fixo durante a animacao" % animation_name
				)
	var walk_origin := boss.position
	for animation_name in [&"walk", &"walk_fase2"]:
		boss.phase = InimigoBossFinal.CombatPhase.FASE_1 if animation_name == &"walk" else InimigoBossFinal.CombatPhase.FASE_2
		for look_left in [false, true]:
			boss.state = InimigoBossFinal.State.WALK
			boss.position = walk_origin
			boss.animated_sprite.play(animation_name)
			boss.animated_sprite.pause()
			boss._set_facing(look_left)
			boss._align_sprite_animation_anchor()
			boss._update_body_hitbox()
			var stable_area_local := boss.to_local(boss.contact_area.global_position)
			var stable_shape_local := boss.to_local(boss.contact_shape.global_position)
			var stable_shape_size := (boss.contact_shape.shape as RectangleShape2D).size
			var stable_box_local := boss.to_local(boss.body_collision.global_position)
			var stable_box_size := (boss.body_collision.shape as RectangleShape2D).size
			var stayed_stable := true
			for frame_index in boss.animated_sprite.sprite_frames.get_frame_count(animation_name):
				boss.animated_sprite.frame = frame_index
				boss.position.x += -2.0 if look_left else 2.0
				boss._update_body_hitbox()
				stayed_stable = (
					stayed_stable
					and boss.to_local(boss.contact_area.global_position).distance_to(stable_area_local) < 0.1
					and boss.to_local(boss.contact_shape.global_position).distance_to(stable_shape_local) < 0.1
					and (boss.contact_shape.shape as RectangleShape2D).size == stable_shape_size
					and boss.to_local(boss.body_collision.global_position).distance_to(stable_box_local) < 0.1
					and (boss.body_collision.shape as RectangleShape2D).size == stable_box_size
				)
			_check(
				stayed_stable,
				"Box acompanha o movimento sem oscilar em %s virado para %s" % [animation_name, "esquerda" if look_left else "direita"]
			)
			boss.position = walk_origin
	boss.animated_sprite.play(&"idle")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 0
	boss._set_facing(false)
	var idle_contact_position := boss.contact_shape.global_position
	var idle_box_position := boss.body_collision.global_position
	boss._begin_attack(&"attack")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 5
	boss._on_frame_changed()
	var attack_contact_position := boss.contact_shape.global_position
	var expected_attack_anchor := boss.animated_sprite.to_global(boss._get_frame_foot_anchor())
	var expected_box_anchor := boss.to_global(
		boss.animated_sprite.transform
		* (boss._get_unshifted_frame_foot_anchor(&"idle", 0) + Vector2(0.0, -boss.tamanho_box_corporal.y * 0.5))
	)
	_check(
		boss.contact_area.global_position.distance_to(boss.to_global(boss.animated_sprite.transform * boss._get_unshifted_frame_foot_anchor(&"idle", 0))) < 0.1
		and boss.attack_area.global_position.distance_to(expected_attack_anchor) < 0.1
		and boss.body_collision.global_position.distance_to(expected_box_anchor) < 0.1
		and (boss.body_collision.shape as RectangleShape2D).size == boss.tamanho_box_corporal,
		"Box fisica usa o tamanho do idle e fica estavel enquanto a hitbox ofensiva acompanha o ataque"
	)
	_check(
		idle_contact_position.distance_to(attack_contact_position) < 0.1
		and idle_box_position.distance_to(boss.body_collision.global_position) < 0.1,
		"Box fisica e ContactShape mantem posicoes estaveis entre idle e ataque"
	)
	_check(
		(boss.contact_shape.shape as RectangleShape2D).size == boss.tamanho_box_corporal
		and (boss.damage_receiver_shape.shape as RectangleShape2D).size == boss.tamanho_box_corporal
		and boss.contact_shape.global_position.distance_to(boss.body_collision.global_position) < 0.1
		and boss.damage_receiver_shape.global_position.distance_to(boss.body_collision.global_position) < 0.1,
		"areas corporais de contato e recepcao de dano nao mantem uma colisao maior que a Box"
	)
	var contact_position_right := boss.contact_shape.global_position
	boss._set_facing(true)
	var contact_position_left := boss.contact_shape.global_position
	_check(
		boss.animated_sprite.flip_h
		and absf(contact_position_left.x + contact_position_right.x - 2.0 * boss.global_position.x) < 0.1,
		"hitboxes acompanham a orientacao espelhada do sprite"
	)
	boss.animated_sprite.position += Vector2(3.0, -2.0)
	boss.animated_sprite.offset = Vector2(4.0, 1.0)
	boss._update_body_hitbox()
	_check(
		boss.contact_area.global_position.distance_to(boss.to_global(boss.animated_sprite.transform * boss._get_unshifted_frame_foot_anchor(&"idle", 0))) < 0.1,
		"Box acompanha a posicao do no visual sem herdar a oscilacao do offset"
	)
	boss.animated_sprite.position = Vector2.ZERO
	boss.animated_sprite.offset = Vector2.ZERO
	boss._set_facing(false)
	boss._finish_action()
	boss._update_body_hitbox()
	boss._begin_attack(&"attack")
	var attack_shape_rectangle := boss.attack_shape.shape as RectangleShape2D
	var expected_attack1_size := boss._normal_hitbox_with_added_reach(boss.tamanho_hitbox_attack_fase1)
	var attack_world_right := boss.attack_shape.global_position.x + attack_shape_rectangle.size.x * absf(boss.attack_shape.global_scale.x) * 0.5
	var body_world_right := boss.body_collision.global_position.x + boss._body_rectangle.size.x * absf(boss.body_collision.global_scale.x) * 0.5
	_check(
		attack_shape_rectangle.size == expected_attack1_size
		and is_zero_approx((expected_attack1_size.x - boss.tamanho_hitbox_attack_fase1.x) * absf(boss.attack_shape.global_scale.x))
		and boss.attack_shape.position.x >= expected_attack1_size.x * 0.5
		and attack_world_right > body_world_right + 50.0,
		"attack acompanha o alcance visivel da animacao a frente do corpo"
	)
	boss._set_facing(true)
	_check(boss.attack_shape.position.x < 0.0, "hitbox de attack se estende a frente quando o boss olha para a esquerda")
	boss.ajuste_hitbox_corpo.x = 2.0
	boss._update_body_hitbox()
	_check(is_equal_approx(boss.contact_shape.position.x, -2.0), "ajuste horizontal do contato acompanha o espelhamento")
	boss.ajuste_hitbox_corpo = Vector2.ZERO
	boss._set_facing(false)
	var boss_scale_before_reach_check := boss.scale
	boss.scale = Vector2(2.5, 2.5)
	boss._begin_attack(&"attack")
	var scaled_attack_rectangle := boss.attack_shape.shape as RectangleShape2D
	_check(
		is_zero_approx(
			(scaled_attack_rectangle.size.x - boss.tamanho_hitbox_attack_fase1.x) * absf(boss.attack_shape.global_scale.x)
		),
		"hitbox normal nao acrescenta alcance alem do tamanho visual da animacao"
	)
	boss.scale = boss_scale_before_reach_check
	boss._update_body_hitbox()
	boss._begin_attack(&"attack2")
	var expected_attack2_size := boss._normal_hitbox_with_added_reach(boss.tamanho_hitbox_attack2_fase1)
	_check(
		(boss.attack_shape.shape as RectangleShape2D).size == expected_attack2_size,
		"attack2 possui dimensoes ofensivas proprias"
	)
	boss.phase = InimigoBossFinal.CombatPhase.FASE_2
	boss._begin_attack(&"attack_fase2")
	var expected_attack_fase2_size := boss._normal_hitbox_with_added_reach(boss.tamanho_hitbox_attack_fase2)
	_check(
		(boss.attack_shape.shape as RectangleShape2D).size == expected_attack_fase2_size,
		"attack_fase2 possui dimensoes ofensivas proprias"
	)
	boss._begin_attack(&"attack2_fase2")
	var expected_attack2_fase2_size := boss._normal_hitbox_with_added_reach(boss.tamanho_hitbox_attack2_fase2)
	_check(
		(boss.attack_shape.shape as RectangleShape2D).size == expected_attack2_fase2_size,
		"attack2_fase2 possui dimensoes ofensivas proprias"
	)
	var normal_shape_size_before_run := (boss.attack_shape.shape as RectangleShape2D).size
	boss._begin_attack(&"runattack_fase2")
	boss.animated_sprite.pause()
	_check(
		(boss.run_attack_shape.shape as RectangleShape2D).size == boss._get_interaction_body_size()
		and normal_shape_size_before_run == (boss.attack_shape.shape as RectangleShape2D).size,
		"runattack_fase2 preserva sua area anterior apesar da reducao das areas corporais"
	)
	for look_left in [false, true]:
		boss._set_facing(look_left)
		var run_reference_size := boss._get_interaction_body_size()
		var run_reference_transform := boss.animated_sprite.global_transform
		run_reference_transform.origin = boss.animated_sprite.to_global(
			boss._get_unshifted_frame_foot_anchor(&"idle", 0) + Vector2(0.0, -run_reference_size.y * 0.5)
		)
		var runattack_matches_box := true
		for frame_index in boss.animated_sprite.sprite_frames.get_frame_count(&"runattack_fase2"):
			boss.animated_sprite.frame = frame_index
			boss._update_body_hitbox()
			var run_transform := boss.run_attack_shape.global_transform
			runattack_matches_box = (
				runattack_matches_box
				and run_transform.origin.distance_to(run_reference_transform.origin) < 0.1
				and run_transform.x.distance_to(run_reference_transform.x) < 0.1
				and run_transform.y.distance_to(run_reference_transform.y) < 0.1
				and (boss.run_attack_shape.shape as RectangleShape2D).size == run_reference_size
			)
		_check(
			runattack_matches_box,
			"runattack mantem sua area durante todos os frames olhando para %s" % ("esquerda" if look_left else "direita")
		)
	boss.animated_sprite.frame = boss.runattack_quadro_inicial - 1
	boss.attack_area.update_frame(boss.animated_sprite.frame)
	await physics_frame
	var runattack_inactive_before_window := not boss.attack_area._is_effectively_active()
	boss.animated_sprite.frame = boss.runattack_quadro_inicial
	boss.attack_area.update_frame(boss.animated_sprite.frame)
	await physics_frame
	var runattack_active_at_window_start := boss.attack_area._is_effectively_active()
	boss.animated_sprite.frame = boss.runattack_quadro_final
	boss.attack_area.update_frame(boss.animated_sprite.frame)
	await physics_frame
	var runattack_active_at_window_end := boss.attack_area._is_effectively_active()
	boss._finish_action()
	await physics_frame
	var runattack_inactive_after_finish := not boss.attack_area._is_effectively_active()
	_check(
		runattack_inactive_before_window
		and runattack_active_at_window_start
		and runattack_active_at_window_end
		and runattack_inactive_after_finish,
		"runattack_fase2 respeita a janela configurada e desativa a hitbox ao terminar"
	)
	boss.phase = InimigoBossFinal.CombatPhase.FASE_1
	boss.state = InimigoBossFinal.State.IDLE
	boss.attack_area.deactivate()
	boss.animated_sprite.play(&"idle")
	player.position.x = boss.global_position.x + 150.0
	boss.attack_cooldown = 10.0
	boss._process_combat_movement(1.0 / 60.0)
	_check(boss.state == InimigoBossFinal.State.IDLE and is_zero_approx(boss.velocity.x), "boss interrompe a caminhada ao entrar no alcance, mesmo durante o intervalo")
	boss._set_facing(false)
	var attack_rectangle := boss.attack_shape.shape as RectangleShape2D
	var attack_bottom := boss.attack_shape.global_position.y + attack_rectangle.size.y * absf(boss.attack_shape.global_scale.y) * 0.5
	var body_bottom := boss.body_collision.global_position.y + (boss.body_collision.shape as RectangleShape2D).size.y * absf(boss.body_collision.global_scale.y) * 0.5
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
	_check(int(player.get("health")) == 5, "contato continuo nao aplica dano repetido")
	powerups.activate_invincibility(2.0)
	_check(powerups.is_invincible(), "invencibilidade existente e reconhecida pelo jogador")
	boss._on_contact_area_body_entered(player)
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
	_check(not powerups.is_invincible(), "invencibilidade pode ser encerrada pelo sistema existente")
	player.position = Vector2(350.0, 550.0)
	for frame in 4:
		await physics_frame
	_check(int(player.get("health")) == 4, "novo contato apos a invulnerabilidade causa dano normalmente")

	player.position = Vector2(500.0, 550.0)
	for frame in 48:
		await physics_frame
	player.set("attacking", true)
	player_sprite.play("Attack1Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.set("sword_hit_targets", {})
	player.get_node("SwordHitBox").set("monitoring", true)
	player.get_node("SwordHitBox/CollisionShape2D").set("disabled", true)
	var phase1_animation_before_hit := boss.animated_sprite.animation
	var phase1_frame_before_hit := boss.animated_sprite.frame
	player.call("_damage_enemy", boss)
	_check(
		boss.health == 29
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == phase1_animation_before_hit
		and boss.animated_sprite.frame == phase1_frame_before_hit
		and is_equal_approx(boss.damage_flash_material.get_shader_parameter("flash_amount"), 1.0),
		"primeira espadada remove 1 HP e pisca sem trocar a animacao"
	)
	player.call("_damage_enemy", boss)
	_check(boss.health == 29, "a mesma espadada nao remove HP novamente")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 4
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	var phase1_animation_before_second_hit := boss.animated_sprite.animation
	var phase1_frame_before_second_hit := boss.animated_sprite.frame
	player.call("_damage_enemy", boss)
	_check(
		boss.health == 28
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == phase1_animation_before_second_hit
		and boss.animated_sprite.frame == phase1_frame_before_second_hit,
		"segunda espadada reduz vida sem interromper idle"
	)
	player.set("attacking", true)
	player_sprite.play("Attack1Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.set("sword_hit_targets", {})
	player.call("_damage_enemy", boss)
	_check(boss.health == 27 and boss.state == InimigoBossFinal.State.IDLE, "terceira espadada tambem pisca sem animacao de hurt")
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.set("sword_hit_targets", {})
	player.call("_damage_enemy", boss)
	_check(boss.health == 26 and boss.animated_sprite.animation == phase1_animation_before_hit, "boss continua recebendo dano sem animacao de hurt")
	boss.set_physics_process(false)

	boss.health = 1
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
	_check(
		boss.health == 39
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == &"idle_fase2"
		and is_equal_approx(boss.damage_flash_material.get_shader_parameter("flash_amount"), 1.0),
		"espadada na fase 2 remove 1 HP e pisca sem trocar idle_fase2"
	)
	player.call("_damage_enemy", boss)
	_check(boss.health == 39, "a mesma espadada na fase 2 conta uma vez")
	player.set("attacking", true)
	player_sprite.play("Attack2Sword")
	player_sprite.frame = 3
	player_sprite.pause()
	player.call("_damage_enemy", boss)
	_check(boss.health == 38 and boss.state == InimigoBossFinal.State.IDLE and boss.animated_sprite.animation == &"idle_fase2", "segundo golpe da fase 2 nao altera a animacao de combate")

	print("BOSS_FINAL_COLLISION: %d verificacoes, %d falhas" % [checks, failures])
	player.audio_hurt.stop()
	player.audio_slash.stop()
	world.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
