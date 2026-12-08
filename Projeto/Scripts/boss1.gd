class_name Boss1
extends CharacterBody2D

const SPELL_SCENE: PackedScene = preload("res://Scenes/Outros/spell.tscn")
const DAMAGE_FLASH_DURATION := 0.12

@export_group("Vida e dano")
@export_range(1, 100, 1) var max_health := 20
@export_range(0, 100, 1) var melee_damage := 2
@export_range(0, 100, 1) var spell_damage := 2

@export_group("Movimento e alcances")
@export var boss_scale := Vector2(2.8, 2.8)
@export_range(0.0, 600.0, 1.0) var move_speed := 130.0
@export_range(0.0, 600.0, 1.0) var melee_range := 165.0
@export_range(0.0, 1200.0, 1.0) var spell_min_range := 180.0
@export_range(0.0, 1200.0, 1.0) var spell_range := 650.0
@export_range(0.0, 300.0, 1.0) var stop_distance := 100.0
@export_range(0.0, 100.0, 1.0) var direction_tolerance := 14.0
@export_range(0.0, 300.0, 1.0) var melee_vertical_tolerance := 90.0

@export_group("Reação a ataques do jogador")
@export_range(0.0, 800.0, 10.0) var hit_knockback_speed := 320.0
@export_range(100.0, 3000.0, 50.0) var hit_knockback_deceleration := 1000.0

@export_group("Imunidade a dano")
@export_range(0, 10, 1) var hits_before_immunity := 0
@export_range(0.0, 5.0, 0.05) var damage_immunity_duration := 0.5

@export_group("Recargas e conjuração")
@export_range(0.1, 20.0, 0.1) var melee_cooldown := 1.4
@export_range(0.1, 30.0, 0.1) var spell_cooldown := 9.0
@export_range(0.0, 20.0, 0.1) var initial_spell_delay := 4.0
@export var spell_scale := Vector2(1.5, 1.5)
@export var spell_offset := Vector2(0.0, -105.0)

@export_group("Frames do golpe melee")
@export_range(0, 9, 1) var melee_hit_start_frame := 4
@export_range(0, 9, 1) var melee_hit_end_frame := 5

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_area: Area2D = $Area2D
@onready var attack_shape_1: CollisionShape2D = $Area2D/CollisionShape2D
@onready var attack_shape_2: CollisionShape2D = $Area2D/CollisionShape2D2
@onready var audio_die: AudioStreamPlayer = $Morte
@onready var audio_slash: AudioStreamPlayer = $Slash
@onready var audio_spell: AudioStreamPlayer = $Spell

var body_collision_origin: Vector2
var animated_sprite_origin: Vector2
var attack_shape_1_origin: Vector2
var attack_shape_2_origin: Vector2
var attack_area_origin: Vector2

var health := 20.0
var facing_left := true
var is_attacking := false
var is_casting := false
var is_hurt := false
var is_dead := false
var melee_cooldown_timer := 0.0
var spell_cooldown_timer := 0.0
var knockback_velocity := Vector2.ZERO
var melee_hit_targets: Dictionary = {}
var damage_flash_tween: Tween
var _hits_received_since_immunity := 0
var _damage_immunity_remaining := 0.0

signal health_changed(current_health: float, max_health: float)
signal died


func _ready() -> void:
	add_to_group("inimigo")
	scale = boss_scale
	health = max_health
	spell_cooldown_timer = initial_spell_delay

	body_collision_origin = body_collision.position
	animated_sprite_origin = animated_sprite.position
	attack_area_origin = attack_area.position
	attack_shape_1_origin = attack_shape_1.position
	attack_shape_2_origin = attack_shape_2.position
	_disable_melee_hitboxes()

	attack_area.body_entered.connect(_on_attack_area_body_entered)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	_update_facing_direction(true)
	animated_sprite.play("Idle")
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_damage_immunity_remaining = maxf(_damage_immunity_remaining - delta, 0.0)
	melee_cooldown_timer = maxf(melee_cooldown_timer - delta, 0.0)
	spell_cooldown_timer = maxf(spell_cooldown_timer - delta, 0.0)
	if not is_on_floor():
		velocity += get_gravity() * delta

	if not is_zero_approx(knockback_velocity.x):
		velocity.x = knockback_velocity.x
		knockback_velocity.x = move_toward(knockback_velocity.x, 0.0, hit_knockback_deceleration * delta)
		move_and_slide()
		return

	if is_attacking or is_casting or is_hurt:
		velocity.x = 0.0
		move_and_slide()
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		velocity.x = 0.0
		_play_anim("Idle")
		move_and_slide()
		return

	var dx := player.global_position.x - global_position.x
	var distance_x := absf(dx)
	if distance_x > direction_tolerance:
		_update_facing_direction(dx < 0.0)

	var distance_y := absf(player.global_position.y - global_position.y)
	if (
		melee_cooldown_timer <= 0.0
		and distance_x <= melee_range
		and distance_y <= melee_vertical_tolerance
	):
		_start_melee_attack()
		move_and_slide()
		return

	if (
		spell_cooldown_timer <= 0.0
		and distance_x >= spell_min_range
		and distance_x <= spell_range
	):
		_start_spell_cast()
		move_and_slide()
		return

	if distance_x > stop_distance:
		velocity.x = signf(dx) * move_speed
		_play_anim("Walk")
	else:
		velocity.x = 0.0
		_play_anim("Idle")
	move_and_slide()


func _update_facing_direction(look_left: bool) -> void:
	facing_left = look_left
	animated_sprite.flip_h = not look_left
	var mirror := 1.0 if look_left else -1.0
	animated_sprite.position.x = animated_sprite_origin.x * mirror
	body_collision.position.x = body_collision_origin.x * mirror
	# Os frames têm o corpo deslocado à direita; este offset compensa o flip
	# para manter o corpo sobre a origem física do chefe.
	attack_area.position.x = attack_area_origin.x * mirror
	attack_shape_1.position.x = attack_shape_1_origin.x * mirror
	attack_shape_2.position.x = attack_shape_2_origin.x * mirror


func _start_melee_attack() -> void:
	is_attacking = true
	melee_cooldown_timer = melee_cooldown
	melee_hit_targets.clear()
	velocity.x = 0.0
	_disable_melee_hitboxes()
	animated_sprite.play("Attack")
	audio_slash.play()
	if melee_hit_start_frame == 0:
		_enable_melee_hitboxes()


func _enable_melee_hitboxes() -> void:
	attack_area.monitoring = true
	attack_shape_1.set_deferred("disabled", false)
	attack_shape_2.set_deferred("disabled", false)
	for body in attack_area.get_overlapping_bodies():
		_try_damage_player(body, melee_damage)


func _disable_melee_hitboxes() -> void:
	attack_area.monitoring = false
	attack_shape_1.set_deferred("disabled", true)
	attack_shape_2.set_deferred("disabled", true)


func _on_attack_area_body_entered(body: Node2D) -> void:
	_try_damage_player(body, melee_damage)


func _try_damage_player(body: Node2D, amount: int) -> void:
	if not is_attacking or not attack_area.monitoring:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var body_id := body.get_instance_id()
	if melee_hit_targets.has(body_id):
		return
	melee_hit_targets[body_id] = true
	body.call("take_damage", amount, self)


func _start_spell_cast() -> void:
	is_casting = true
	spell_cooldown_timer = spell_cooldown
	velocity.x = 0.0
	_disable_melee_hitboxes()
	animated_sprite.play("Cast")
	audio_spell.play()


func _cast_spell_on_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var spell := SPELL_SCENE.instantiate() as Node2D
	if spell == null:
		return
	spell.set("damage", spell_damage)
	spell.scale = spell_scale
	get_parent().add_child(spell)
	spell.global_position = player.global_position + spell_offset


func _on_frame_changed() -> void:
	if animated_sprite.animation != "Attack" or not is_attacking:
		return
	var frame := animated_sprite.frame
	if frame >= melee_hit_start_frame and frame <= melee_hit_end_frame:
		_enable_melee_hitboxes()
	else:
		_disable_melee_hitboxes()


func _on_animation_finished() -> void:
	match animated_sprite.animation:
		"Attack":
			is_attacking = false
			melee_cooldown_timer = melee_cooldown
			_disable_melee_hitboxes()
			_play_anim("Idle")
		"Cast":
			_cast_spell_on_player()
			is_casting = false
			_play_anim("Idle")
		"Hurt":
			is_hurt = false
			_play_anim("Idle")
		"Death":
			queue_free()


func take_damage(amount: float = 1.0, attacker: Node2D = null) -> void:
	if is_dead or health <= 0 or amount <= 0 or _damage_immunity_remaining > 0.0:
		return
	health = maxf(health - amount, 0.0)
	_flash_white()
	health_changed.emit(health, max_health)
	if is_zero_approx(health):
		_die()
	else:
		if hits_before_immunity > 0 and damage_immunity_duration > 0.0:
			_hits_received_since_immunity += 1
			if _hits_received_since_immunity >= hits_before_immunity:
				_hits_received_since_immunity = 0
				_damage_immunity_remaining = damage_immunity_duration
		_apply_knockback(attacker)
		if not is_attacking and not is_casting and not is_hurt:
			is_hurt = true
			velocity.x = 0.0
			animated_sprite.play("Hurt")


func _apply_knockback(attacker: Node2D) -> void:
	if not is_instance_valid(attacker):
		return
	var direction := signf(global_position.x - attacker.global_position.x)
	if is_zero_approx(direction):
		direction = 1.0 if facing_left else -1.0
	knockback_velocity.x = direction * hit_knockback_speed


func _die() -> void:
	is_dead = true
	is_attacking = false
	is_casting = false
	is_hurt = false
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_disable_melee_hitboxes()
	body_collision.set_deferred("disabled", true)
	died.emit()
	animated_sprite.play("Death")
	audio_die.play()


func stop_battle() -> void:
	if is_dead:
		return
	is_attacking = false
	is_casting = false
	is_hurt = false
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	_disable_melee_hitboxes()
	animated_sprite.pause()
	set_physics_process(false)


func _flash_white() -> void:
	var flash_material := animated_sprite.material as ShaderMaterial
	if flash_material == null:
		return
	if damage_flash_tween and damage_flash_tween.is_running():
		damage_flash_tween.kill()
	flash_material.set_shader_parameter("flash_amount", 1.0)
	damage_flash_tween = create_tween()
	damage_flash_tween.tween_method(_set_damage_flash, 1.0, 0.0, DAMAGE_FLASH_DURATION)


func _set_damage_flash(amount: float) -> void:
	var flash_material := animated_sprite.material as ShaderMaterial
	if flash_material != null:
		flash_material.set_shader_parameter("flash_amount", amount)


func _play_anim(anim_name: String) -> void:
	if animated_sprite.animation != anim_name:
		animated_sprite.play(anim_name)
