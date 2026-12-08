extends CharacterBody2D

const GameInputService := preload("res://Scripts/game_input.gd")
const FastFall := preload("res://Scripts/fast_fall.gd")
const JumpBuffer := preload("res://Scripts/jump_buffer.gd")
const DashEnemyCollisions := preload("res://Scripts/dash_enemy_collisions.gd")
const JumpAscent := preload("res://Scripts/jump_ascent.gd")
const PlayerDamageFeedback := preload("res://Scripts/player_damage_feedback.gd")
const KunaiSpriteFrames := preload("res://Scripts/kunai_player_sprite.gd")

# --- VARIÁVEIS DE BALANCEAMENTO ---
const SPEED_RIGHT = 100.0
@export var SPEED_LEFT = 750.0
const SPEED_NO_CONVEYOR = 400.0
var esteira_node: Node2D = null
const DRAG_ACCELERATION = 8000.0
const EXIT_RUN_ACCELERATION := 1600.0
const JUMP_VELOCITY = -450.0
const DASH_SPEED_RIGHT := 550.0
@export var DASH_SPEED_LEFT := 850.0
const DASH_COOLDOWN := 0.5 # Segundos de espera após o fim do dash.
const MAX_HEALTH := 6
const SWORD_DAMAGE := 1
const ATTACK_HIT_FRAME := 3
const SHOOT_FRAME := 1
const MAX_SHURIKENS := 4
const SHURIKEN_RECHARGE_SECONDS := 5.0
const PLAYER_KNOCKBACK_STRENGTH := 200.0
const PLAYER_KNOCKBACK_DECAY := 800.0
const DEATH_FRAGMENT_COLUMNS := 16
const DEATH_FRAGMENT_ROWS := 32
const PROJETIL_SCENE := preload("res://Scenes/Outros/shuriken.tscn")

# --- VARIÁVEIS DE ARRUMAMENTO --- #
const FLIP_FIX = 17.0
const SWORD_FLIP_FIX = 26.0
const ATTACK1_OFFSET_LEFT = Vector2(-32, 0)
const ATTACK2_OFFSET_LEFT = Vector2(-32, 0)
const SHOOT_OFFSET_LEFT = Vector2(-32, 0)

@export_group("Arsenal")
@export var shuriken_enabled := false
@export var katana_unlocked := true

@export_group("Fast Fall")
@export var fast_fall_enabled := true
@export_range(1.0, 10.0, 0.1, "or_greater") var fast_fall_gravity_multiplier := FastFall.GRAVITY_MULTIPLIER
@export_range(0.0, 1200.0, 1.0, "or_greater", "suffix:px/s") var fast_fall_initial_speed := FastFall.INITIAL_SPEED
@export_range(1.0, 1200.0, 1.0, "or_greater", "suffix:px/s") var fast_fall_max_speed := FastFall.MAX_SPEED

@export_group("Jump Buffering")
@export var jump_buffer_enabled := true
@export_range(0.0, 1.0, 0.01, "or_greater", "suffix:s") var jump_buffer_duration := JumpBuffer.DEFAULT_DURATION

@export_group("Subida do pulo")
@export_range(1.0, 2.0, 0.01) var jump_ascent_multiplier := JumpAscent.DEFAULT_MULTIPLIER

@export_group("Dano")
@export_range(0.0, 3.0, 0.05, "or_greater", "suffix:s") var damage_invulnerability_duration := PlayerDamageFeedback.DEFAULT_PROTECTION_DURATION

@onready var _game_input: GameInputService = get_node("/root/GameInput")
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sword_hitbox: Area2D = $SwordHitBox
@onready var sword_hitbox_shape: CollisionShape2D = $SwordHitBox/CollisionShape2D
@onready var audio_slash: AudioStreamPlayer = $AudioStreamPlayer
@onready var audio_hurt: AudioStreamPlayer = $AudioHurt
@onready var ponto_disparo: Marker2D = get_node_or_null("PontoDisparo")

const COLLISIONS_OFFSETS = {
	"Idle": Vector2(0.0, -20.0),
	"Running": Vector2(12.0, -20.0),
	"Jump": Vector2(3.0, -20.0),
	"Fall": Vector2(3.0, -20.0),
	"Attack1Sword": Vector2(0.0, -20.0),
	"Attack2Sword": Vector2(0.0, -20.0),
	"Dash": Vector2(12.0, -20.0),
	"Shuriken": Vector2(0.0, -20.0)
}

var facing_direction = 1
var attacking := false
var shooting := false
var combo_request := false
var attack_held := false
var sword_hitbox_shape_origin: Vector2
var health := MAX_HEALTH
var took_damage := false
var sword_hit_targets: Dictionary = {}
var _damage_feedback := PlayerDamageFeedback.new()
var knockback_velocity := Vector2.ZERO
var tem_esteira := false
var air_jump_available := true
var _fast_fall := FastFall.new()
var _jump_buffer := JumpBuffer.new()
var dashing := false
var _dash_collisions := DashEnemyCollisions.new(self)
var dash_direction := 1.0
var dash_cooldown_timer := 0.0
var shuriken_spawned := false
var shuriken_recharge_remaining := PackedFloat32Array()
var _shuriken_recharge_queue: Array[int] = []
var _shuriken_direction := Vector2.ZERO
var _pending_shuriken_slot := -1
var _katana_sprite_frames: SpriteFrames
var _exit_run_speed := 0.0
var _exit_run_frame_size := Vector2.ZERO
var victory_sequence_locked := false

signal health_changed(current_health: int, max_health: int)
signal damage_received
signal shuriken_state_changed(unlocked: bool, charge_progress: PackedFloat32Array)
signal attack_without_katana
signal died
signal left_screen_after_finish

func update_collision() -> void:
	var anim: String = animated_sprite.animation

	if not COLLISIONS_OFFSETS.has(anim):
		return

	var offset: Vector2 = COLLISIONS_OFFSETS[anim]

	if animated_sprite.flip_h and anim in ["Idle", "Jump", "Fall", "Attack1Sword", "Attack2Sword", "Shuriken"]:
		offset.x = -offset.x + FLIP_FIX

	collision.position = offset


func update_sprite_offset() -> void:
	var anim := animated_sprite.animation

	if animated_sprite.flip_h:
		if anim == "Attack1Sword":
			animated_sprite.offset = ATTACK1_OFFSET_LEFT
		elif anim == "Attack2Sword":
			animated_sprite.offset = ATTACK2_OFFSET_LEFT
		elif anim == "Shuriken":
			animated_sprite.offset = SHOOT_OFFSET_LEFT
		else:
			animated_sprite.offset = Vector2.ZERO
	else:
		animated_sprite.offset = Vector2.ZERO


func attack() -> void:
	if victory_sequence_locked or shooting or dashing:
		return
	if not katana_unlocked:
		attack_without_katana.emit()

	attack_held = true

	if not attacking:
		attacking = true
		combo_request = false
		animated_sprite.play("Attack1Sword")
		audio_slash.play()

	elif animated_sprite.animation == "Attack1Sword":
		combo_request = true


func executar_disparo(gamepad_direction := Vector2.ZERO) -> void:
	if victory_sequence_locked:
		return
	if not _has_shuriken_access():
		return
	if attacking or shooting or dashing:
		return
	var slot := _find_ready_shuriken_slot()
	if slot < 0:
		return

	_pending_shuriken_slot = slot

	_shuriken_direction = gamepad_direction
	if _shuriken_direction == Vector2.ZERO:
		animated_sprite.flip_h = get_global_mouse_position().x < global_position.x
	elif not is_zero_approx(_shuriken_direction.x):
		animated_sprite.flip_h = _shuriken_direction.x < 0.0
	update_collision()
	update_sprite_offset()
	update_sword_hitbox_direction()
	update_ponto_disparo_direction()

	shooting = true
	shuriken_spawned = false
	disable_sword_hitbox()
	animated_sprite.play("Shuriken")

	if SHOOT_FRAME == 0:
		shuriken_spawned = true
		atirar()


func _has_shuriken_access() -> bool:
	# A cena controla em quais fases a arma está disponível. O SaveManager
	# controla progressão, mas não deve bloquear testes ou partidas iniciadas direto na Fase 4+.
	return shuriken_enabled


func get_shuriken_indicator_state() -> Dictionary:
	return {
		"unlocked": _has_shuriken_access(),
		"charge_progress": _get_shuriken_charge_progress(),
	}


func _find_ready_shuriken_slot() -> int:
	for index in range(shuriken_recharge_remaining.size()):
		if shuriken_recharge_remaining[index] <= 0.0:
			return index
	return -1


func _get_shuriken_charge_progress() -> PackedFloat32Array:
	var progress := PackedFloat32Array()
	progress.resize(shuriken_recharge_remaining.size())
	var ready_count := progress.size() - _shuriken_recharge_queue.size()
	for index in ready_count:
		progress[index] = 1.0
	if not _shuriken_recharge_queue.is_empty():
		var remaining := shuriken_recharge_remaining[_shuriken_recharge_queue[0]]
		var fraction := 1.0 - remaining / SHURIKEN_RECHARGE_SECONDS
		# A carga ativa precisa permanecer abaixo de 1 mesmo após arredondar para float32.
		progress[ready_count] = clampf(fraction, 0.0, 0.99999994)
	return progress


func _emit_shuriken_state_changed() -> void:
	shuriken_state_changed.emit(_has_shuriken_access(), _get_shuriken_charge_progress())


func _update_shuriken_recharges(delta: float) -> void:
	var time_left := delta
	var recharged := false
	while not _shuriken_recharge_queue.is_empty() and time_left > 0.0:
		var slot := _shuriken_recharge_queue[0]
		var remaining := shuriken_recharge_remaining[slot]
		var elapsed := minf(remaining, time_left)
		shuriken_recharge_remaining[slot] = maxf(remaining - elapsed, 0.0)
		time_left -= elapsed
		if shuriken_recharge_remaining[slot] <= 0.0:
			_shuriken_recharge_queue.pop_front()
			recharged = true
		else:
			break
	if not _shuriken_recharge_queue.is_empty() or recharged:
		_emit_shuriken_state_changed()

func _on_frame_changed() -> void:
	if shooting and animated_sprite.animation == "Shuriken":
		if animated_sprite.frame == SHOOT_FRAME and not shuriken_spawned:
			shuriken_spawned = true
			atirar()

func atirar() -> void:
	if PROJETIL_SCENE == null or _pending_shuriken_slot < 0:
		return

	var projetil := PROJETIL_SCENE.instantiate()
	if projetil == null:
		return
	var spawn_pos := ponto_disparo.global_position if ponto_disparo else global_position
	projetil.global_position = spawn_pos

	# O cursor é lido no quadro do disparo. A mira do controle é fixada ao iniciar a animação.
	projetil.direction = spawn_pos.direction_to(get_global_mouse_position()) if _shuriken_direction == Vector2.ZERO else _shuriken_direction

	var parent := get_parent()
	if parent == null:
		projetil.free()
		return
	parent.add_child(projetil)
	shuriken_recharge_remaining[_pending_shuriken_slot] = SHURIKEN_RECHARGE_SECONDS
	_shuriken_recharge_queue.append(_pending_shuriken_slot)
	_pending_shuriken_slot = -1
	_emit_shuriken_state_changed()


func _on_animation_finished() -> void:
	if animated_sprite.animation == "Aparecendo":
		animated_sprite.play("Idle")
	elif attacking and animated_sprite.animation == "Attack1Sword":
		if combo_request:
			combo_request = false
			animated_sprite.play("Attack2Sword")
			audio_slash.play()
		else:
			attacking = false
			update_sword_hitbox()

	elif attacking and animated_sprite.animation == "Attack2Sword":
		if attack_held:
			combo_request = false
			animated_sprite.play("Attack1Sword")
			audio_slash.play()
		else:
			attacking = false
			combo_request = false
			update_sword_hitbox()
	elif animated_sprite.animation == "Dash":
		finish_dash()
	elif animated_sprite.animation == "Shuriken":
		shooting = false
		_pending_shuriken_slot = -1

func enable_sword_hitbox() -> void:
	if not katana_unlocked:
		disable_sword_hitbox()
		return
	sword_hitbox.monitoring = true
	sword_hitbox_shape.set_deferred("disabled", false)
	
func disable_sword_hitbox() -> void:
	sword_hitbox.monitoring = false
	sword_hitbox_shape.set_deferred("disabled", true)

func update_sword_hitbox() -> void:
	var anim := animated_sprite.animation
	var attack_animation := anim == "Attack1Sword" or anim == "Attack2Sword" or anim == "Attack3Sword"
	if katana_unlocked and attacking and attack_animation and animated_sprite.frame == ATTACK_HIT_FRAME:
		enable_sword_hitbox()
	else:
		disable_sword_hitbox()
		
func update_sword_hitbox_direction() -> void:
	var shape_position := sword_hitbox_shape_origin
	if animated_sprite.flip_h:
		shape_position.x = -SWORD_FLIP_FIX
	else:
		shape_position.x = abs(shape_position.x)
	sword_hitbox_shape.position = shape_position

func update_ponto_disparo_direction() -> void:
	if ponto_disparo:
		if animated_sprite.flip_h:
			ponto_disparo.position.x = -abs(ponto_disparo.position.x)
		else:
			ponto_disparo.position.x = abs(ponto_disparo.position.x)

func take_damage(amount: int = 1, attacker: Node2D = null) -> void:
	if (
		victory_sequence_locked
		or dashing
		or _exit_run_speed > 0.0
		or health <= 0
		or amount <= 0
		or _damage_feedback.is_protected()
		or ($PowerUps as PlayerPowerUps).is_invincible()
	):
		return

	_damage_feedback.start(animated_sprite, damage_invulnerability_duration)
	if is_instance_valid(attacker):
		_apply_knockback_from(attacker)

	audio_hurt.play()
	took_damage = true
	damage_received.emit()
	if amount >= health:
		die()
	else:
		health -= amount
		health_changed.emit(health, get_max_health())

## Derrota direta, inclusive quando o motivo não causa dano convencional.
func die() -> void:
	if victory_sequence_locked or health <= 0 or _exit_run_speed > 0.0:
		return
	health = 0
	_damage_feedback.clear(animated_sprite)
	dashing = false
	_dash_collisions.clear()
	clear_jump_buffer()
	health_changed.emit(health, get_max_health())
	_explode_body()
	died.emit()
	queue_free()

func get_max_health() -> int:
	return ($PowerUps as PlayerPowerUps).get_health_capacity(MAX_HEALTH)

func _apply_knockback_from(attacker: Node2D) -> void:
	var direction := signf(global_position.x - attacker.global_position.x)
	if is_zero_approx(direction):
		direction = -1.0 if animated_sprite.flip_h else 1.0
	knockback_velocity.x = direction * PLAYER_KNOCKBACK_STRENGTH

func _explode_body() -> void:
	var frames := animated_sprite.sprite_frames
	if frames == null or not frames.has_animation(animated_sprite.animation):
		return

	var frame_texture := frames.get_frame_texture(animated_sprite.animation, animated_sprite.frame)
	if frame_texture == null:
		return

	var explosion_parent := get_parent()
	if explosion_parent == null:
		explosion_parent = get_tree().current_scene
	if explosion_parent == null:
		return

	var texture_size := Vector2(frame_texture.get_size())
	var piece_size := texture_size / Vector2(DEATH_FRAGMENT_COLUMNS, DEATH_FRAGMENT_ROWS)
	var explosion_center := animated_sprite.to_global(animated_sprite.offset + texture_size * 0.5)

	for row in range(DEATH_FRAGMENT_ROWS):
		for column in range(DEATH_FRAGMENT_COLUMNS):
			var source_position := Vector2(column, row) * piece_size
			var displayed_x := source_position.x
			if animated_sprite.flip_h:
				displayed_x = texture_size.x - source_position.x - piece_size.x

			var atlas := AtlasTexture.new()
			atlas.atlas = frame_texture
			atlas.region = Rect2(source_position, piece_size)
			atlas.filter_clip = true

			var fragment := Sprite2D.new()
			fragment.texture = atlas
			fragment.centered = true
			fragment.flip_h = animated_sprite.flip_h
			fragment.modulate = animated_sprite.modulate
			fragment.z_index = animated_sprite.z_index + 1
			explosion_parent.add_child(fragment)
			fragment.global_position = animated_sprite.to_global(
				animated_sprite.offset + Vector2(displayed_x, source_position.y) + piece_size * 0.5
			)
			fragment.global_rotation = animated_sprite.global_rotation
			fragment.global_scale = animated_sprite.global_scale

			var direction := fragment.global_position - explosion_center
			if direction.length_squared() < 0.001:
				direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
			direction = (direction.normalized() + Vector2(
				randf_range(-0.35, 0.35),
				randf_range(-0.35, 0.35)
			)).normalized()

			var target_position := fragment.global_position + direction * randf_range(45.0, 100.0)
			target_position.y += randf_range(10.0, 35.0)
			var duration := randf_range(0.35, 0.6)
			var tween := fragment.create_tween()
			tween.set_parallel(true)
			tween.tween_property(fragment, "global_position", target_position, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(fragment, "rotation", randf_range(-PI, PI), duration)
			tween.tween_property(fragment, "modulate:a", 0.0, duration * 0.6).set_delay(duration * 0.4)
			tween.set_parallel(false)
			tween.tween_callback(fragment.queue_free)

func _on_sword_hitbox_body_entered(body: Node2D) -> void:
	_damage_enemy(body)

func _on_sword_hitbox_area_entered(area: Area2D) -> void:
	if not area.is_in_group("enemy_damage_receiver"):
		return
	var enemy := area.get_parent() as Node2D
	if enemy != null:
		_damage_enemy(enemy)

func _on_combat_animation_changed() -> void:
	var anim := animated_sprite.animation
	if anim != &"Dash":
		finish_dash()
	if anim != "Attack1Sword" and anim != "Attack2Sword":
		return

	# Cada animação é um golpe separado.
	sword_hit_targets.clear()

func _damage_enemy(body: Node2D) -> void:
	var anim := animated_sprite.animation
	if not katana_unlocked or not sword_hitbox.monitoring or not attacking:
		return
	if anim != "Attack1Sword" and anim != "Attack2Sword":
		return
	if animated_sprite.frame != ATTACK_HIT_FRAME:
		return
	if body == self or not body.is_in_group("inimigo"):
		return
	if not body.has_method("take_damage"):
		return

	var body_id := body.get_instance_id()
	if sword_hit_targets.has(body_id):
		return

	sword_hit_targets[body_id] = true
	body.call("take_damage", SWORD_DAMAGE, self)

func _ready() -> void:
	_katana_sprite_frames = animated_sprite.sprite_frames
	if not katana_unlocked:
		animated_sprite.sprite_frames = KunaiSpriteFrames.build_frames()
	shuriken_recharge_remaining.resize(MAX_SHURIKENS)
	platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING
	add_to_group("player")
	esteira_node = get_tree().get_first_node_in_group("esteira")
	tem_esteira = esteira_node != null
	animated_sprite.animation_changed.connect(update_collision)
	animated_sprite.animation_changed.connect(update_sprite_offset)
	animated_sprite.animation_changed.connect(update_sword_hitbox)
	animated_sprite.animation_changed.connect(_on_combat_animation_changed)
	animated_sprite.frame_changed.connect(update_sword_hitbox)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	sword_hitbox.body_entered.connect(_on_sword_hitbox_body_entered)
	sword_hitbox.area_entered.connect(_on_sword_hitbox_area_entered)
	sword_hitbox_shape_origin = sword_hitbox_shape.position

	update_collision()
	update_sprite_offset()
	update_sword_hitbox()
	update_sword_hitbox_direction()
	update_ponto_disparo_direction()
	animated_sprite.play("Aparecendo")
	_emit_shuriken_state_changed()


func unlock_katana() -> void:
	if katana_unlocked:
		return
	katana_unlocked = true
	attacking = false
	combo_request = false
	attack_held = false
	sword_hit_targets.clear()
	disable_sword_hitbox()
	if _katana_sprite_frames != null:
		animated_sprite.sprite_frames = _katana_sprite_frames
	var next_animation := "Idle"
	if not is_on_floor():
		next_animation = "Jump" if velocity.y < 0.0 else "Fall"
	animated_sprite.play(next_animation)

func start_dash() -> void:
	if dashing or shooting or dash_cooldown_timer > 0.0:
		return

	attacking = false
	combo_request = false
	attack_held = false
	sword_hit_targets.clear()
	dash_cooldown_timer = DASH_COOLDOWN
	dashing = true
	_dash_collisions.start(collision)
	_fast_fall.reset()

	# Define a direção com base na orientação do sprite.
	dash_direction = -1.0 if animated_sprite.flip_h else 1.0

	# Inicia o impulso horizontal e interrompe o movimento vertical.
	var dash_speed := DASH_SPEED_RIGHT if dash_direction > 0 else DASH_SPEED_LEFT
	velocity = Vector2(dash_direction * dash_speed, 0.0)

	# Garante que a hitbox da espada fique desativada.
	disable_sword_hitbox()

	# Reproduz a animação do dash.
	animated_sprite.play("Dash")

func finish_dash() -> void:
	if dashing:
		dashing = false
		_dash_collisions.finish()

func _exit_tree() -> void:
	_damage_feedback.clear(animated_sprite)
	dashing = false
	_dash_collisions.clear()

func clear_jump_buffer() -> void:
	_jump_buffer.reset()


func lock_for_victory_sequence(play_fall_animation: bool = true) -> void:
	victory_sequence_locked = true
	clear_jump_buffer()
	finish_dash()
	attacking = false
	shooting = false
	combo_request = false
	attack_held = false
	shuriken_spawned = false
	_pending_shuriken_slot = -1
	knockback_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	disable_sword_hitbox()
	animated_sprite.play("Fall" if play_fall_animation else "Idle")
	set_physics_process(false)


func unlock_after_victory_sequence() -> void:
	victory_sequence_locked = false
	velocity = Vector2.ZERO
	animated_sprite.rotation = 0.0
	animated_sprite.play("Idle")
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_dash_collisions.restore_separated()
	_update_shuriken_recharges(delta)
	if _exit_run_speed > 0.0:
		_process_exit_run(delta)
		return

	if is_on_floor():
		air_jump_available = true
		_fast_fall.reset()

	if not dashing:
		dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)

	if animated_sprite.animation == "Aparecendo":
		clear_jump_buffer()
		velocity = Vector2.ZERO
		return
	
	# AQUI É O DASH
	if (
		_game_input.gameplay_just_pressed(&"dash")
		and is_zero_approx(knockback_velocity.x)
	):
		start_dash()

	var jumping := _jump_buffer.should_jump(
		_game_input.gameplay_just_pressed(&"pular"),
		not dashing and air_jump_available,
		jump_buffer_duration if jump_buffer_enabled else 0.0,
		delta
	)

	# Enquanto o dash estiver ativo, ignora o movimento normal.
	if dashing:
		var dash_speed := DASH_SPEED_RIGHT if dash_direction > 0 else DASH_SPEED_LEFT
		velocity.x = dash_direction * dash_speed
		velocity.y = 0.0

		_dash_collisions.move_during_dash()
		return

	# 1–2. O pulo tem prioridade e exige um novo toque para cancelar a subida.
	var base_gravity_step := get_gravity() * delta
	if not is_on_floor():
		var gravity_step := base_gravity_step
		var down_pressed := fast_fall_enabled and not jumping and _game_input.gameplay_just_pressed(&"mover_baixo")
		if not jumping and not down_pressed:
			gravity_step.y = JumpAscent.gravity_for_tick(velocity.y, gravity_step.y, jump_ascent_multiplier)
		if fast_fall_enabled and not jumping:
			velocity = _fast_fall.apply(velocity, gravity_step,
					fast_fall_gravity_multiplier, fast_fall_initial_speed, fast_fall_max_speed,
					down_pressed)
		else:
			_fast_fall.reset()
			velocity += gravity_step
	if jumping:
		air_jump_available = is_on_floor()
		velocity.y = JumpAscent.launch_velocity(JUMP_VELOCITY, base_gravity_step.y, jump_ascent_multiplier)

	# 3. Ataque Melee
	if _game_input.gameplay_just_pressed(&"attack"):
		attack()

	if not Input.is_action_pressed(&"attack"):
		attack_held = false

	# 4. Disparo de Projétil
	if _game_input.gameplay_just_pressed(&"shuriken"):
		var facing := Vector2.LEFT if animated_sprite.flip_h else Vector2.RIGHT
		executar_disparo(_game_input.shuriken_gamepad_direction(facing))

	# 5. Direção do eixo X
	var direction := _game_input.horizontal_direction()
	
	# 6. Movimento horizontal (mantém a física da esteira durante o tiro).
	if not is_zero_approx(knockback_velocity.x):
		velocity.x = knockback_velocity.x
	elif _is_on_car():
		# move_and_slide transporta o jogador; aqui só entra o movimento relativo.
		velocity.x = direction * SPEED_NO_CONVEYOR
	elif direction != 0:
		var target_speed := SPEED_NO_CONVEYOR
		if tem_esteira:
			target_speed = SPEED_RIGHT if direction > 0 else SPEED_LEFT
		velocity.x = direction * target_speed
	else:
		var current_drag := 0.0
		if tem_esteira and is_instance_valid(esteira_node):
			current_drag = esteira_node.get_scroll_speed()
		var target_speed_x := -current_drag
		velocity.x = move_toward(
			velocity.x,
			target_speed_x,
			DRAG_ACCELERATION * delta
		)

	# 7. Flip do sprite (trava a direção enquanto estiver atirando)
	if direction != 0 and not shooting:
		animated_sprite.flip_h = direction < 0
		update_collision()
		update_sprite_offset()
		update_sword_hitbox_direction()
		update_ponto_disparo_direction()

	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, PLAYER_KNOCKBACK_DECAY * delta)
	move_and_slide()

	# 8. Máquina de estados da animação
	if not attacking and not shooting:
		if not is_on_floor():
			if velocity.y < 0:
				animated_sprite.play("Jump")
			else:
				animated_sprite.play("Fall")

		elif direction != 0:
			animated_sprite.play("Running")

		else:
			animated_sprite.play("Idle")

## A fase encerra seus eventos e deixa o chão disponível para a corrida.
func start_exit_run(speed: float = SPEED_NO_CONVEYOR) -> void:
	if _exit_run_speed > 0.0 or health <= 0:
		return
	clear_jump_buffer()
	_exit_run_speed = maxf(speed, 1.0)
	_damage_feedback.clear(animated_sprite)
	attacking = false
	attack_held = false
	combo_request = false
	shooting = false
	_pending_shuriken_slot = -1
	finish_dash()
	knockback_velocity = Vector2.ZERO
	tem_esteira = false
	# Mantém a máscara do chão. Desativa a detecção do jogador por ameaças.
	collision_layer = 0
	disable_sword_hitbox()
	animated_sprite.flip_h = false
	_play_exit_animation()

	var frames := animated_sprite.sprite_frames
	for frame in frames.get_frame_count(&"Running"):
		var texture := frames.get_frame_texture(&"Running", frame)
		if texture != null:
			_exit_run_frame_size = _exit_run_frame_size.max(texture.get_size())


func _process_exit_run(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	var target_speed := _exit_run_speed if is_on_floor() else 0.0
	velocity.x = move_toward(velocity.x, target_speed, EXIT_RUN_ACCELERATION * delta)
	move_and_slide()
	_play_exit_animation()
	if not is_on_floor():
		return

	# Usa o maior quadro da corrida para que nenhuma troca de frame volte a
	# colocar um pixel na tela depois de sinalizar a saída.
	var origin := animated_sprite.offset
	if animated_sprite.centered:
		origin -= _exit_run_frame_size * 0.5
	var bounds := animated_sprite.get_global_transform_with_canvas() * Rect2(origin, _exit_run_frame_size)
	if bounds.position.x >= get_viewport_rect().end.x:
		set_physics_process(false)
		left_screen_after_finish.emit()


func _play_exit_animation() -> void:
	if is_on_floor():
		animated_sprite.play(&"Running")
	elif velocity.y < 0.0:
		animated_sprite.play(&"Jump")
	else:
		animated_sprite.play(&"Fall")


func _is_on_car() -> bool:
	if not is_on_floor():
		return false
	for index in range(get_slide_collision_count()):
		var contact := get_slide_collision(index)
		var body := contact.get_collider()
		if body is Node and body.is_in_group("car_platform"):
			if contact.get_normal().dot(up_direction) > cos(floor_max_angle):
				return true
	return false
