extends SceneTree
## Executar com: Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/level_3_test.gd

const LEVEL_PATH := "res://Scenes/Fases/Level_3.tscn"
const LEVEL_FOUR_PATH := "res://Scenes/Fases/Level_4.tscn"
const LEGACY_BOSS_FIGHT_PATH := "res://Scenes/Fases/BossFight.tscn"
const SAVE_PATH := "user://daydream_runner_progress.cfg"
var failures := 0
var had_save_before_test := false
var save_snapshot := PackedByteArray()
var save_restored := false
var save_snapshot_ok := true


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FALHA: ", message)


func run() -> void:
	_snapshot_save()
	if not save_snapshot_ok:
		printerr("LEVEL_3: teste cancelado para preservar o save existente")
		quit(1)
		return
	var legacy_scene := load(LEGACY_BOSS_FIGHT_PATH) as PackedScene
	var legacy_battle := legacy_scene.instantiate()
	var legacy_player: CharacterBody2D = legacy_battle.get_node("Player")
	var legacy_boss: Boss1 = legacy_battle.get_node("Boss1")
	check(legacy_player.collision_layer == 4 and legacy_player.collision_mask == 11 and legacy_boss.collision_layer == 8 and legacy_boss.collision_mask == 5, "BossFight antiga permite contato físico com o corpo do chefe")
	check(legacy_boss.boss_scale.is_equal_approx(Vector2(1.8, 1.8)), "BossFight antiga usa a escala corrigida")
	legacy_battle.free()
	change_scene_to_file(LEVEL_PATH)
	await scene_changed
	var level = current_scene
	var save_manager := root.get_node("SaveManager")
	var player: CharacterBody2D = level.get_node("Player")
	var player_sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var boss: Boss1 = level.get_node("Boss1")
	check(level.scene_file_path == LEVEL_PATH, "abre a fase 3 diretamente")
	check(get_nodes_in_group("esteira").is_empty() and not player.get("tem_esteira"), "arena sem esteira")
	check(level.camera.global_position.is_equal_approx(Vector2(640, 360)), "câmera fixa")
	check(level.get_node_or_null("Backdrop/School") != null and level.get_node_or_null("Backdrop/WindowFrame") != null, "janela central com vista da escola")
	check(level.get_node_or_null("Backdrop/FloorVisual") != null and level.get_node_or_null("Backdrop/Road") == null, "piso estático de sala de aula")
	check(level.get_node("Arena/Floor") is StaticBody2D, "chão sólido")
	check(level.get_node("Arena/WallLeft") is StaticBody2D and level.get_node("Arena/WallRight") is StaticBody2D, "limites laterais")
	check(int(level.boss_health_bar.value) == boss.health, "HUD inicial do chefe")
	check(boss.boss_scale.is_equal_approx(Vector2(1.8, 1.8)) and boss.scale.is_equal_approx(Vector2(1.8, 1.8)), "escala ampliada do chefe aplicada")
	check(boss.body_collision.global_scale.is_equal_approx(boss.scale) and boss.attack_shape_1.global_scale.is_equal_approx(boss.scale) and boss.attack_shape_2.global_scale.is_equal_approx(boss.scale), "colisões e hitboxes seguem a escala do chefe")
	check(player.collision_layer == 4 and player.collision_mask == 11, "jogador usa camada própria e máscara da arena/inimigos/Boss1")
	check(boss.collision_layer == 8 and boss.collision_mask == 5 and boss.attack_area.collision_layer == 0 and boss.attack_area.collision_mask == player.collision_layer, "corpo do chefe colide com arena e jogador; área melee monitora apenas o jogador")
	check(boss.body_collision.get_parent() == boss and boss.attack_shape_1.get_parent() == boss.attack_area and boss.attack_shape_2.get_parent() == boss.attack_area, "apenas o colisor corporal fica direto sob Boss1")
	var player_sword_hitbox: Area2D = player.get_node("SwordHitBox")
	check((player_sword_hitbox.collision_mask & boss.collision_layer) != 0, "ataques do jogador continuam detectando o Boss1")
	var powerup_contact: Area2D = (player.get_node("PowerUps") as PlayerPowerUps).get("_contact") as Area2D
	check((powerup_contact.collision_mask & boss.collision_layer) != 0, "contato ofensivo de power-ups continua detectando o Boss1")
	check(is_equal_approx(boss.melee_range, 165.0) and is_equal_approx(boss.stop_distance, 100.0) and boss.melee_range > boss.stop_distance and is_equal_approx(boss.spell_min_range, 180.0) and boss.melee_damage == 2, "alcances recalibrados mantêm prioridade melee com 2 de dano")
	check(boss.melee_hit_start_frame == 4 and boss.melee_hit_end_frame == 5, "hitboxes sincronizadas com o impacto nos quadros 4 e 5")
	check(not boss.body_collision.disabled and not boss.attack_area.monitoring and boss.attack_shape_1.disabled and boss.attack_shape_2.disabled, "colisor do corpo fica ativo e hitboxes do golpe começam desligadas")
	var sprite_frames: SpriteFrames = boss.animated_sprite.sprite_frames
	var animation_names := ["Idle", "Walk", "Attack", "Cast", "Hurt", "Death"]
	var reference_frame_size: Vector2 = sprite_frames.get_frame_texture("Idle", 0).get_size()
	for animation_name in animation_names:
		var should_loop: bool = animation_name == "Idle" or animation_name == "Walk"
		check(sprite_frames.get_animation_loop(animation_name) == should_loop, "loop de %s configurado" % animation_name)
		for animation_frame in sprite_frames.get_frame_count(animation_name):
			check(sprite_frames.get_frame_texture(animation_name, animation_frame).get_size() == reference_frame_size, "quadros de %s preservam alinhamento" % animation_name)
	var boss_body_shape := boss.body_collision.shape as RectangleShape2D
	check(boss.body_collision.position.is_equal_approx(Vector2(0, 6)), "colisor corporal cobre dos pes ate o tronco")
	var jump_speed := absf(float(player.get_script().get_script_constant_map()["JUMP_VELOCITY"]))
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var max_jump_height: float = jump_speed * jump_speed / (2.0 * gravity)
	var scaled_boss_height: float = boss_body_shape.size.y * boss.scale.y
	check(scaled_boss_height < max_jump_height, "colisão do chefe cabe no arco máximo do pulo")
	check(boss.spell_cooldown >= 8.0 and boss.spell_cooldown <= 10.0, "recarga da Spell entre 8 e 10 segundos")
	check(is_equal_approx(boss.initial_spell_delay, 4.0) and is_equal_approx(boss.spell_cooldown_timer, 4.0), "atraso inicial da Spell de 4 segundos")

	boss.set_physics_process(false)
	boss.take_damage(1, player)
	check(boss.health == boss.max_health - 1 and int(level.boss_health_bar.value) == boss.health, "dano e barra do Boss1")
	check(level.score_system.get_score() == level.points_per_boss_hit, "pontuação ao acertar o chefe")
	check(boss.is_hurt and boss.animated_sprite.animation == "Hurt", "Hurt começa quando o chefe recebe dano fora de uma ação")
	for frame in 60:
		if not boss.is_hurt:
			break
		await process_frame
	check(not boss.is_hurt and boss.animated_sprite.animation == "Idle", "Hurt termina e retorna para Idle sem travar")

	boss._update_facing_direction(false)
	check(boss.animated_sprite.flip_h, "sprite vira para a direita")
	check(is_equal_approx(boss.attack_area.position.x, -boss.attack_area_origin.x), "área melee espelhada")
	check(is_equal_approx(boss.attack_shape_1.position.x, -boss.attack_shape_1_origin.x), "primeira hitbox espelhada")
	check(is_equal_approx(boss.attack_shape_2.position.x, -boss.attack_shape_2_origin.x), "segunda hitbox espelhada")
	boss._update_facing_direction(true)

	boss._start_melee_attack()
	boss.animated_sprite.frame = boss.melee_hit_start_frame - 1
	boss._on_frame_changed()
	await physics_frame
	check(not boss.attack_area.monitoring and boss.attack_shape_1.disabled and boss.attack_shape_2.disabled, "hitboxes e monitoramento ficam desligados antes do impacto")
	boss.animated_sprite.frame = boss.melee_hit_start_frame
	boss._on_frame_changed()
	await physics_frame
	check(boss.attack_area.monitoring and not boss.attack_shape_1.disabled and not boss.attack_shape_2.disabled, "as duas hitboxes melee ativam juntas no quadro de impacto")
	boss.animated_sprite.frame = boss.melee_hit_end_frame
	boss._on_frame_changed()
	await physics_frame
	check(boss.attack_area.monitoring and not boss.attack_shape_1.disabled and not boss.attack_shape_2.disabled, "hitboxes permanecem ativas no segundo quadro de impacto")
	boss.animated_sprite.frame = boss.melee_hit_end_frame + 1
	boss._on_frame_changed()
	await physics_frame
	check(not boss.attack_area.monitoring and boss.attack_shape_1.disabled and boss.attack_shape_2.disabled, "hitboxes e monitoramento desligam depois do impacto")
	boss.is_attacking = false
	boss._disable_melee_hitboxes()
	boss.animated_sprite.play("Idle")

	var floor_y: float = level.floor_height
	var boss_body_bottom_offset: float = (boss.body_collision.position.y + boss_body_shape.size.y * 0.5) * boss.scale.y
	var grounded_boss_y: float = floor_y - boss_body_bottom_offset
	boss.set_physics_process(false)
	boss.position = Vector2(660.0, grounded_boss_y)
	boss.velocity = Vector2.ZERO
	boss._update_facing_direction(true)
	boss.animated_sprite.play("Idle")
	player.set_physics_process(true)
	player.position = Vector2(465.0, floor_y)
	player.velocity = Vector2.ZERO
	for frame in 90:
		await physics_frame
		if player.is_on_floor() and player_sprite.animation != "Aparecendo":
			break
	check(player.is_on_floor(), "jogador pronto no chão antes do teste de salto")
	Input.action_press("mover_tras")
	var player_stopped_at_boss_body := false
	var previous_player_x := player.global_position.x
	for frame in 120:
		await physics_frame
		if absf(player.global_position.x - previous_player_x) < 0.05 and player.global_position.x < boss.global_position.x:
			player_stopped_at_boss_body = true
			break
		previous_player_x = player.global_position.x
	Input.action_release("mover_tras")
	var distance_to_boss_body := boss.global_position.x - player.global_position.x
	check(player_stopped_at_boss_body and distance_to_boss_body >= 85.0 and distance_to_boss_body <= 115.0, "jogador se aproxima do Boss1 e para no colisor corporal")
	player.velocity = Vector2.ZERO
	player.position = Vector2(465.0, floor_y)
	for frame in 30:
		await physics_frame
		if player.is_on_floor():
			break
	Input.action_press("mover_tras")
	Input.action_press("pular")
	await physics_frame
	Input.action_release("pular")
	var crossed_boss := false
	var lowest_jump_clearance := INF
	for frame in 60:
		await physics_frame
		if absf(player.global_position.x - boss.global_position.x) <= 60.0:
			lowest_jump_clearance = minf(lowest_jump_clearance, floor_y - player.global_position.y)
		if player.global_position.x > boss.global_position.x + 75.0:
			crossed_boss = true
			break
	Input.action_release("mover_tras")
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	check(crossed_boss and lowest_jump_clearance > scaled_boss_height, "pulo com corrida passa por cima do colisor corporal do Boss1")

	player.position = Vector2(840.0, floor_y)
	boss.spell_cooldown_timer = 5.0
	boss.melee_cooldown_timer = 1.0
	boss.set_physics_process(true)
	await physics_frame
	check(not boss.facing_left and boss.animated_sprite.flip_h and boss.animated_sprite.animation == "Walk", "Boss1 vira e caminha após o jogador passar para o outro lado")
	var walk_frame_start: int = boss.animated_sprite.frame
	for frame in 14:
		await process_frame
	check(boss.animated_sprite.animation == "Walk" and boss.animated_sprite.frame != walk_frame_start, "Walk avanca sem travar no ciclo")
	boss.set_physics_process(false)
	player.position = Vector2(boss.position.x - 100.0, floor_y)
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	boss.position.y = grounded_boss_y
	boss.velocity = Vector2.ZERO
	boss.is_attacking = false
	boss.is_casting = false
	boss.is_hurt = false
	boss.animated_sprite.play("Idle")
	boss._update_facing_direction(true)
	boss.spell_cooldown_timer = 10.0
	boss.melee_cooldown_timer = 0.0
	var health_before_melee := int(player.get("health"))
	var melee_impact_frames: Array[int] = []
	var melee_health_callable := func(current_health: int, _max_health: int) -> void:
		if current_health < health_before_melee:
			melee_impact_frames.append(boss.animated_sprite.frame)
	player.connect("health_changed", melee_health_callable)
	boss.set_physics_process(true)
	for frame in 3:
		await physics_frame
		if boss.is_attacking:
			break
	check(boss.is_attacking and boss.animated_sprite.animation == "Attack", "melee real começa quando jogador está no alcance")
	boss.set_physics_process(false)
	boss.take_damage(1, player)
	check(boss.is_attacking and not boss.is_hurt and boss.animated_sprite.animation == "Attack", "dano recebido nao interrompe Attack com Hurt")
	var melee_preimpact_clear := true
	for frame in 90:
		if boss.animated_sprite.frame >= boss.melee_hit_start_frame:
			break
		if int(player.get("health")) != health_before_melee or boss.attack_area.monitoring or not boss.attack_shape_1.disabled or not boss.attack_shape_2.disabled:
			melee_preimpact_clear = false
		await process_frame
	check(melee_preimpact_clear and int(player.get("health")) == health_before_melee, "Boss1 não causa dano antes do quadro de impacto")
	for frame in 40:
		if not melee_impact_frames.is_empty():
			break
		await physics_frame
	check(melee_impact_frames.size() == 1 and (melee_impact_frames[0] == 4 or melee_impact_frames[0] == 5), "dano melee ocorre uma única vez no quadro 4 ou 5")
	for frame in 160:
		if not boss.is_attacking:
			break
		await process_frame
	await physics_frame
	check(not boss.is_attacking and boss.animated_sprite.animation == "Idle", "Attack termina naturalmente e retorna para Idle")
	check(int(player.get("health")) == health_before_melee - 2, "golpe melee aplica exatamente 2 de dano por alvo")
	check(not boss.attack_area.monitoring and boss.attack_shape_1.disabled and boss.attack_shape_2.disabled, "hitboxes desligam ao concluir Attack")
	player.disconnect("health_changed", melee_health_callable)
	player.set("health", health_before_melee)
	player.set("knockback_velocity", Vector2.ZERO)
	player.emit_signal("health_changed", health_before_melee, int(player.call("get_max_health")))
	boss.set_physics_process(false)

	player.position = Vector2(boss.position.x + 100.0, floor_y)
	boss.position.y = grounded_boss_y
	boss.velocity = Vector2.ZERO
	boss.is_attacking = false
	boss.is_casting = false
	boss.is_hurt = false
	boss.animated_sprite.play("Idle")
	boss.spell_cooldown_timer = 0.0
	boss.melee_cooldown_timer = 0.0
	boss.set_physics_process(true)
	await physics_frame
	check(boss.is_attacking and not boss.is_casting and boss.animated_sprite.animation == "Attack", "melee tem prioridade sobre Spell em curta distância")
	check(boss.melee_cooldown_timer > 1.3, "ataque melee reinicia sua recarga")
	boss.animated_sprite.animation_finished.emit()
	boss.set_physics_process(false)
	boss.animated_sprite.play("Idle")
	boss.melee_cooldown_timer = 0.25
	boss.spell_cooldown_timer = 0.0
	boss.set_physics_process(true)
	await physics_frame
	check(not boss.is_attacking and not boss.is_casting, "espera melee impede Spell em curta distância")
	for frame in 30:
		await physics_frame
		if boss.is_attacking:
			break
	check(boss.is_attacking and not boss.is_casting, "melee inicia quando sua recarga termina")
	boss.set_physics_process(false)
	boss.is_attacking = false
	boss.is_casting = false
	boss.animated_sprite.play("Idle")

	player.position = Vector2(boss.position.x + 179.0, floor_y)
	boss.melee_cooldown_timer = 1.0
	boss.spell_cooldown_timer = 0.0
	boss.set_physics_process(true)
	await physics_frame
	check(not boss.is_casting, "alcance mínimo impede Spell em distância menor que 180")
	boss.set_physics_process(false)
	player.position.x = boss.position.x + 200.0
	boss.spell_cooldown_timer = 0.1
	boss.set_physics_process(true)
	await physics_frame
	check(not boss.is_casting, "Spell aguarda a recarga")
	boss.spell_cooldown_timer = 0.0
	await physics_frame
	check(boss.is_casting and boss.animated_sprite.animation == "Cast", "Spell volta em distância média após a recarga")
	check(boss.spell_cooldown_timer > 8.9 and boss.spell_cooldown_timer <= 9.0, "Spell reinicia recarga ao conjurar")
	boss.set_physics_process(false)
	boss.is_casting = false
	boss.animated_sprite.play("Idle")
	boss.position = Vector2(990.0, grounded_boss_y)
	boss.velocity = Vector2.ZERO
	boss._update_facing_direction(true)
	boss.spell_cooldown_timer = boss.initial_spell_delay
	player.position = Vector2(260.0, floor_y)
	player.set_physics_process(true)
	await physics_frame
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO

	var spell_scene := load("res://Scenes/Outros/spell.tscn") as PackedScene
	var spell := spell_scene.instantiate() as Node2D
	spell.scale = boss.spell_scale
	level.add_child(spell)
	spell.global_position = player.global_position + boss.spell_offset
	spell.animated_sprite.pause()
	check(((spell.get_node("HittBox") as Area2D).collision_mask & player.collision_layer) != 0, "Spell continua detectando jogador na camada própria")
	player.set_physics_process(false)
	for frame in 60:
		if player_sprite.animation != "Aparecendo":
			break
		await process_frame
	await physics_frame
	check(is_equal_approx(spell.animated_sprite.speed_scale, 0.55), "animação lenta mantém o telegraph legível")
	check(spell.animated_sprite.scale.is_equal_approx(Vector2(1.0, 2.0)), "raio visual alongado até o chão")
	check(spell.scale.is_equal_approx(Vector2(1.5, 1.5)), "escala maior da Spell")
	check(is_equal_approx(spell.shape_topo.position.y, 0.0) and is_equal_approx(spell.shape_inicial.position.y, 30.0) and is_equal_approx(spell.shape_final.position.y, 62.0), "hitboxes seguem a coluna vertical do raio")
	check(spell.shape_topo.disabled and spell.shape_inicial.disabled and spell.shape_final.disabled, "portal abre sem hitboxes no frame inicial")
	var health_before_spell: int = player.get("health")
	spell.animated_sprite.frame = 6
	spell._on_frame_changed()
	await physics_frame
	check(spell.shape_topo.disabled and spell.shape_inicial.disabled and spell.shape_final.disabled, "hitboxes continuam desligadas durante a abertura")
	var opening_seconds: float = float(spell.top_hit_start_frame) / (16.0 * spell.animation_speed_scale)
	player.set_physics_process(true)
	Input.action_press("mover_tras")
	await create_timer(opening_seconds).timeout
	Input.action_release("mover_tras")
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	check(absf(player.global_position.x - spell.global_position.x) > 100.0, "corrida sai da coluna durante o telegraph")
	spell.animated_sprite.frame = spell.top_hit_start_frame
	spell._on_frame_changed()
	await physics_frame
	check(not spell.shape_topo.disabled and spell.shape_inicial.disabled and spell.shape_final.disabled, "região superior ativa após o telegraph")
	spell.animated_sprite.frame = spell.initial_hit_start_frame
	spell._on_frame_changed()
	await physics_frame
	check(not spell.shape_topo.disabled and not spell.shape_inicial.disabled and spell.shape_final.disabled, "raio ativa a região intermediária em seguida")
	spell.animated_sprite.frame = spell.final_hit_start_frame
	spell._on_frame_changed()
	await physics_frame
	check(not spell.shape_topo.disabled and not spell.shape_inicial.disabled and not spell.shape_final.disabled, "região final ativa quando o raio desce")
	check(int(player.get("health")) == health_before_spell, "jogador que correu para fora da área esquiva da Spell")
	spell.animated_sprite.frame = spell.damage_end_frame + 1
	spell._on_frame_changed()
	await physics_frame
	check(spell.shape_topo.disabled and spell.shape_inicial.disabled and spell.shape_final.disabled, "hitboxes desligam após o impacto")
	var spell_damage: int = spell.damage
	spell._try_damage_player(player)
	spell._try_damage_player(player)
	check(int(player.get("health")) == health_before_spell - spell_damage, "Spell causa dano apenas uma vez")
	spell.queue_free()
	await process_frame

	var impact_spell := spell_scene.instantiate() as Node2D
	impact_spell.scale = boss.spell_scale
	level.add_child(impact_spell)
	impact_spell.global_position = player.global_position + boss.spell_offset
	impact_spell.animated_sprite.pause()
	await physics_frame
	impact_spell.animated_sprite.frame = impact_spell.final_hit_start_frame
	impact_spell._on_frame_changed()
	await physics_frame
	await physics_frame
	var health_after_dodge: int = player.get("health")
	check(impact_spell.has_hit_player and health_after_dodge == health_before_spell - spell_damage * 2, "raio atinge quem permanece na área quando desce")
	impact_spell._try_damage_player(player)
	check(int(player.get("health")) == health_after_dodge, "contato com as regiões sobrepostas não repete o dano")
	impact_spell.queue_free()
	await process_frame

	boss._start_spell_cast()
	check(is_equal_approx(boss.spell_cooldown_timer, 9.0), "conjuração reinicia recarga de 9 segundos")
	boss.take_damage(1, player)
	check(boss.is_casting and not boss.is_hurt and boss.animated_sprite.animation == "Cast", "dano recebido nao interrompe Cast com Hurt")
	for frame in 150:
		if not boss.is_casting:
			break
		await process_frame
	check(not boss.is_casting and boss.animated_sprite.animation == "Idle", "Cast termina naturalmente e retorna para Idle")
	var cast_spells := get_nodes_in_group("boss_spell")
	check(not cast_spells.is_empty(), "Cast instancia uma Spell")
	if not cast_spells.is_empty():
		var spawned: Node2D = cast_spells.back()
		check(spawned.get_parent() == level, "Spell pertence à arena, não ao chefe")
		check(spawned.scale.is_equal_approx(boss.spell_scale), "escala exportada aplicada ao instanciar")
		var expected_spell_position := player.global_position + boss.spell_offset
		check(spawned.global_position.is_equal_approx(expected_spell_position), "Spell surge acima do jogador")
	for active_spell in get_nodes_in_group("boss_spell"):
		active_spell.queue_free()

	boss.take_damage(9999, player)
	check(boss.is_dead and not boss.is_hurt and boss.animated_sprite.animation == "Death", "Death interrompe estados anteriores sem ser sobrescrita por Hurt")
	boss.take_damage(1, player)
	check(boss.animated_sprite.animation == "Death" and boss.health == 0, "dano adicional não sobrescreve nem reinicia Death")
	for frame in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == LEVEL_FOUR_PATH:
			break
	check(current_scene != null and current_scene.scene_file_path == LEVEL_FOUR_PATH, "vitória transita para a fase 4")
	check(bool(save_manager.call("is_stage_unlocked", 4)), "SaveManager libera a fase 4")
	check(int(save_manager.call("get_stage_score", 3)) > 0, "SaveManager registra o score da fase 3")
	var reloaded_manager: Node = load("res://Scripts/save_manager.gd").new()
	root.add_child(reloaded_manager)
	check(bool(reloaded_manager.call("is_stage_unlocked", 4)), "progresso persiste ao recarregar o SaveManager")
	check(int(reloaded_manager.call("get_stage_score", 3)) == int(save_manager.call("get_stage_score", 3)), "score persistido pode ser lido novamente")
	reloaded_manager.queue_free()

	change_scene_to_file(LEVEL_PATH)
	await scene_changed
	for frame in 3:
		await process_frame
	var retry_level = current_scene
	retry_level.get_node("Player").emit_signal("died")
	check(retry_level.get_node("Interface/EndOverlay").visible, "Game Over exibe o overlay")
	retry_level.retry_button.emit_signal("pressed")
	await scene_changed
	for frame in 3:
		await process_frame
	check(current_scene.scene_file_path == LEVEL_PATH and int(current_scene.player.get("health")) == 6, "Retry recria a batalha")
	_restore_save()

	print("LEVEL_3: ", "PASS" if failures == 0 else "%d falhas" % failures)
	quit(0 if failures == 0 else 1)


func _snapshot_save() -> void:
	had_save_before_test = FileAccess.file_exists(SAVE_PATH)
	if not had_save_before_test:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		save_snapshot_ok = false
		printerr("FALHA: não foi possível preservar o save antes do teste")
		return
	save_snapshot = file.get_buffer(file.get_length())
	file.close()


func _restore_save() -> void:
	if save_restored:
		return
	save_restored = true
	if had_save_before_test:
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file == null:
			failures += 1
			printerr("FALHA: não foi possível restaurar o save após o teste")
			return
		file.store_buffer(save_snapshot)
		file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
		var error := DirAccess.remove_absolute(absolute_path)
		if error != OK:
			failures += 1
			printerr("FALHA: não foi possível remover o save temporário do teste")
