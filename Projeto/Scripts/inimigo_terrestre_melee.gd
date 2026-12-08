extends CharacterBody2D

const HIT_FLASH_SHADER := preload("res://Shaders/hit_flash.gdshader")
const SCORE_SOURCE: StringName = &"enemy_defeated"

signal died
signal health_changed(current_health: float, max_health: float)

@export_group("Combate")
@export_range(1, 100, 1) var max_health := 2
@export_range(1, 20, 1) var damage := 1
@export_range(0.0, 500.0, 1.0, "suffix:px/s") var move_speed := 95.0
@export_range(1.0, 200.0, 1.0, "suffix:px") var attack_range := 68.0
@export_range(0.0, 120.0, 1.0, "suffix:px") var vertical_tolerance := 82.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var attack_cooldown := 1.5
@export_range(0.0, 100.0, 0.5, "suffix:px") var direction_tolerance := 8.0

@export_group("Janela do ataque")
@export var alternate_attack: StringName = &""
@export_range(0.1, 4.0, 0.1) var animation_speed_scale := 2.0
@export_range(0, 17, 1) var attack_hit_start_frame := 7
@export_range(0, 17, 1) var attack_hit_end_frame := 9
@export_range(0.5, 4.0, 0.1) var hurt_animation_speed_scale := 2.0

@export_group("Alinhamento do sprite — compensação X por frame")
@export var alignment_origin := Vector2(0.0, -18.0)
@export var rest_offset_y := 2.5
@export var walk_offset_y := 2.0
@export var attack_frame_offsets_x := PackedFloat32Array([
	12.0, 12.0, 11.9, 10.1, 9.4, 8.9, 9.0, 5.4, 5.3,
	5.5, 5.5, 5.6, 5.9, 7.7, 10.1, 12.2, 12.0, 12.0
])
@export var hurt_frame_offsets_x := PackedFloat32Array([2.5, 1.4, 5.7, 7.1, 4.9, 2.2, 2.5, 2.5])
@export var death_frame_offsets_x := PackedFloat32Array([
	-2.1, 1.4, 2.2, 3.6, 3.6, 3.6, 3.6, 3.4, 2.9, 2.4, 2.7, 2.9, 3.1, 3.0, 3.0
])
@export var idle_frame_offsets_x := PackedFloat32Array([5.5, 5.4, 5.4, 5.1, 4.1, 3.6, 4.0, 4.7, 5.5, 5.5, 5.5])
@export var walk_frame_offsets_x := PackedFloat32Array([4.3, 4.3, 4.4, 4.5, 4.3, 4.2, 4.2, 3.9, 3.8, 3.8, 3.8, 3.8, 4.0])

@export_group("Hitbox")
@export var attack_area_origin := Vector2(0.0, -18.0)
@export var attack_shape_origin := Vector2(22.0, 0.0)
@export_range(0.0, 1.0, 0.05) var flash_duration := 0.12

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var attack_area: Area2D = $AttackArea
@onready var attack_shape: CollisionShape2D = $AttackArea/AttackShape
@onready var audio_swing: AudioStreamPlayer = $Swing
@onready var audio_die: AudioStreamPlayer = $Morte

var health := 2.0
var attack_cooldown_timer := 0.0
var _player: Node2D
var _facing_right := true
var _is_attacking := false
var _is_hurt := false
var _is_dead := false
var _attack_animation: StringName = &""
var _hitbox_active := false
var _hit_targets: Dictionary = {}
var _score_awarded := false
var _damage_flash_tween: Tween
var _flash_material: ShaderMaterial


func _ready() -> void:
	add_to_group("inimigo")
	health = max_health
	collision_layer = 2
	collision_mask = 1
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	animated_sprite.material = _flash_material
	animated_sprite.animation_changed.connect(_on_animation_changed)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	for animation_name in [&"Attack", &"Dano", &"Dead"]:
		if animated_sprite.sprite_frames.has_animation(animation_name):
			animated_sprite.sprite_frames.set_animation_loop(animation_name, false)
	if animated_sprite.sprite_frames.has_animation(alternate_attack):
		animated_sprite.sprite_frames.set_animation_loop(alternate_attack, false)
	for animation_name in [&"Idle", &"Walk"]:
		if animated_sprite.sprite_frames.has_animation(animation_name):
			animated_sprite.sprite_frames.set_animation_loop(animation_name, true)
	animated_sprite.speed_scale = animation_speed_scale
	_set_attack_hitbox_active(false)
	_update_attack_hitbox_mirror()
	animated_sprite.play("Idle")
	_update_sprite_alignment()
	health_changed.emit(health, max_health)


func is_ground_enemy() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	attack_cooldown_timer = maxf(attack_cooldown_timer - delta, 0.0)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0

	if _hitbox_active:
		_check_overlapping_player()
	if _is_attacking or _is_hurt:
		velocity.x = 0.0
		move_and_slide()
		return

	_player = _find_player() if not is_instance_valid(_player) else _player
	if not is_instance_valid(_player):
		velocity.x = 0.0
		_play_locomotion_animation()
		move_and_slide()
		return
	_sync_attack_collision_mask()

	var dx := _player.global_position.x - global_position.x
	var dy := absf(_player.global_position.y - global_position.y)
	if absf(dx) > direction_tolerance:
		_set_facing_right(dx > 0.0)

	if absf(dx) <= attack_range and dy <= vertical_tolerance and attack_cooldown_timer <= 0.0:
		_start_attack()
		velocity.x = 0.0
	elif absf(dx) > attack_range:
		velocity.x = signf(dx) * move_speed
		_play_locomotion_animation()
	else:
		velocity.x = 0.0
		_play_locomotion_animation()

	move_and_slide()


func _find_player() -> Node2D:
	var candidate := get_tree().get_first_node_in_group("player")
	return candidate as Node2D if candidate is Node2D else null


func _sync_attack_collision_mask() -> void:
	if _player is CollisionObject2D:
		var player_layer := (_player as CollisionObject2D).collision_layer
		if attack_area.collision_mask != player_layer:
			attack_area.collision_mask = player_layer


func _set_facing_right(value: bool) -> void:
	if _facing_right == value:
		return
	_facing_right = value
	animated_sprite.flip_h = not _facing_right
	_update_sprite_alignment()
	_update_attack_hitbox_mirror()


func _update_attack_hitbox_mirror() -> void:
	var mirror := 1.0 if _facing_right else -1.0
	attack_area.position = Vector2(attack_area_origin.x * mirror, attack_area_origin.y)
	attack_shape.position = Vector2(attack_shape_origin.x * mirror, attack_shape_origin.y)


func _frame_offsets_for_animation() -> PackedFloat32Array:
	if animated_sprite.animation == _attack_animation:
		return attack_frame_offsets_x
	match animated_sprite.animation:
		&"Dano":
			return hurt_frame_offsets_x
		&"Dead":
			return death_frame_offsets_x
		&"Walk":
			return walk_frame_offsets_x
		&"Idle":
			return idle_frame_offsets_x
	return PackedFloat32Array()


func _update_sprite_alignment() -> void:
	if not is_instance_valid(animated_sprite):
		return
	var offsets := _frame_offsets_for_animation()
	var frame := animated_sprite.frame
	var frame_offset_x := offsets[frame] if frame >= 0 and frame < offsets.size() else 0.0
	var mirror := 1.0 if _facing_right else -1.0
	animated_sprite.position = Vector2((alignment_origin.x + frame_offset_x) * mirror, alignment_origin.y)
	animated_sprite.offset.y = _vertical_compensation_for_animation()


func _vertical_compensation_for_animation() -> float:
	match animated_sprite.animation:
		&"Walk":
			return walk_offset_y
		&"Idle", &"Dano", &"Dead":
			return rest_offset_y
	return 0.0


func _start_attack() -> void:
	_is_attacking = true
	attack_cooldown_timer = attack_cooldown
	_hit_targets.clear()
	velocity.x = 0.0
	_set_attack_hitbox_active(false)
	animated_sprite.speed_scale = animation_speed_scale
	var use_alternate := (
		_attack_animation == &"Attack"
		and animated_sprite.sprite_frames.has_animation(alternate_attack)
	)
	_attack_animation = alternate_attack if use_alternate else &"Attack"
	animated_sprite.play(_attack_animation)
	audio_swing.play()
	_update_attack_window()


func _update_attack_window() -> void:
	var active := (
		_is_attacking
		and animated_sprite.animation == _attack_animation
		and animated_sprite.frame >= attack_hit_start_frame
		and animated_sprite.frame <= attack_hit_end_frame
	)
	_set_attack_hitbox_active(active)


func _set_attack_hitbox_active(active: bool) -> void:
	if _hitbox_active == active:
		return
	_hitbox_active = active
	attack_area.set_deferred("monitoring", active)
	attack_shape.set_deferred("disabled", not active)
	if active:
		_check_overlapping_player()


func _check_overlapping_player() -> void:
	if not attack_area.monitoring:
		return
	for body in attack_area.get_overlapping_bodies():
		_try_damage_player(body)


func _on_attack_area_body_entered(body: Node2D) -> void:
	_try_damage_player(body)


func _try_damage_player(body: Node2D) -> void:
	if not _is_attacking or not _hitbox_active:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var body_id := body.get_instance_id()
	if _hit_targets.has(body_id):
		return
	_hit_targets[body_id] = true
	# A arma pode tocar o jogador antes de os corpos se encostarem.
	var powers := body.get_node_or_null("PowerUps") as PlayerPowerUps
	if powers != null and powers.try_defeat_on_contact(self):
		return
	body.call("take_damage", damage, self)


func _on_animation_changed() -> void:
	_update_sprite_alignment()
	_update_attack_window()


func _on_frame_changed() -> void:
	_update_sprite_alignment()
	_update_attack_window()


func _on_animation_finished() -> void:
	if _is_attacking and animated_sprite.animation == _attack_animation:
		_is_attacking = false
		_set_attack_hitbox_active(false)
		_play_locomotion_animation()
		return
	match animated_sprite.animation:
		&"Dano":
			_is_hurt = false
			animated_sprite.speed_scale = animation_speed_scale
			_play_locomotion_animation()
		&"Dead":
			queue_free()


func _play_locomotion_animation() -> void:
	if _is_dead or _is_attacking or _is_hurt:
		return
	animated_sprite.speed_scale = animation_speed_scale
	if absf(velocity.x) > 2.0:
		if animated_sprite.animation != &"Walk":
			animated_sprite.play("Walk")
	else:
		if animated_sprite.animation != &"Idle":
			animated_sprite.play("Idle")


func take_damage(amount: float = 1.0, _attacker: Node2D = null) -> void:
	if _is_dead or amount <= 0:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	_flash_white()
	if is_zero_approx(health):
		_die()
	elif not _is_attacking and not _is_hurt:
		_is_hurt = true
		velocity.x = 0.0
		animated_sprite.speed_scale = hurt_animation_speed_scale
		animated_sprite.play("Dano")


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_is_attacking = false
	_is_hurt = false
	_set_attack_hitbox_active(false)
	body_shape.set_deferred("disabled", true)
	collision_layer = 0
	collision_mask = 0
	_award_score()
	died.emit()
	animated_sprite.speed_scale = animation_speed_scale
	animated_sprite.play("Dead")
	audio_die.play()


func _award_score() -> void:
	if _score_awarded:
		return
	_score_awarded = true
	var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score != null:
		score.award(SCORE_SOURCE)


func _flash_white() -> void:
	if _damage_flash_tween and _damage_flash_tween.is_running():
		_damage_flash_tween.kill()
	_flash_material.set_shader_parameter("flash_amount", 1.0)
	_damage_flash_tween = create_tween()
	_damage_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, flash_duration)


func _set_flash_amount(amount: float) -> void:
	_flash_material.set_shader_parameter("flash_amount", amount)
