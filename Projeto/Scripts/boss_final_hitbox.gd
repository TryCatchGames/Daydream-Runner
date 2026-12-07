class_name BossFinalHitbox
extends Area2D

@onready var attack_shape: CollisionShape2D = $AttackShape
@onready var run_attack_shape: CollisionShape2D = $RunAttackShape

var _animation: StringName = &""
var _damage := 0
var _first_frame := 0
var _last_frame := -1
var _current_frame := -1
var _active_window := false
var _hit_targets: Dictionary = {}
var _facing_left := false
var _shape_offset := Vector2.ZERO

signal player_hit(player: Node2D)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = false
	var melee_rectangle := attack_shape.shape as RectangleShape2D
	if melee_rectangle != null:
		attack_shape.shape = melee_rectangle.duplicate()
	var run_rectangle := run_attack_shape.shape as RectangleShape2D
	if run_rectangle != null:
		run_attack_shape.shape = run_rectangle.duplicate()
	body_entered.connect(_on_body_entered)


func begin_attack(animation_name: StringName, damage: int, first_frame: int, last_frame: int, hitbox_size: Vector2) -> void:
	_animation = animation_name
	_damage = damage
	_first_frame = first_frame
	_last_frame = last_frame
	_current_frame = -1
	_hit_targets.clear()
	_shape_offset = Vector2(hitbox_size.x * 0.5, -hitbox_size.y * 0.5)
	_set_shape_size(hitbox_size)
	_update_shape_positions()
	_set_active(false)


func update_frame(frame: int) -> void:
	if _animation.is_empty():
		return
	_current_frame = frame
	_set_active(frame >= _first_frame and frame <= _last_frame)


func deactivate() -> void:
	_animation = &""
	_damage = 0
	_current_frame = -1
	_set_active(false)


func set_facing(look_left: bool) -> void:
	_facing_left = look_left
	_update_shape_positions()


func _update_shape_positions() -> void:
	var forward := -1.0 if _facing_left else 1.0
	var shape_position := Vector2(_shape_offset.x * forward, _shape_offset.y)
	attack_shape.position = shape_position
	run_attack_shape.position = shape_position


func _set_shape_size(size: Vector2) -> void:
	var melee_rectangle := attack_shape.shape as RectangleShape2D
	var run_rectangle := run_attack_shape.shape as RectangleShape2D
	if melee_rectangle != null:
		melee_rectangle.size = size
	if run_rectangle != null:
		run_rectangle.size = size


func _set_active(active: bool) -> void:
	var was_active := _active_window
	_active_window = active
	var is_run_attack := _animation == &"runattack_fase2"
	set_deferred("monitoring", active)
	attack_shape.set_deferred("disabled", not active or is_run_attack)
	run_attack_shape.set_deferred("disabled", not active or not is_run_attack)
	if active and not was_active:
		call_deferred("_check_overlapping_players")


func _check_overlapping_players() -> void:
	await get_tree().physics_frame
	if not _is_effectively_active():
		return
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not _is_effectively_active() or _damage <= 0:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var body_id := body.get_instance_id()
	if _hit_targets.has(body_id):
		return
	_hit_targets[body_id] = true
	var boss := _get_boss()
	if boss == null:
		return
	body.call("take_damage", _damage, boss)
	player_hit.emit(body)


func _is_effectively_active() -> bool:
	if not _active_window or not monitoring or _animation.is_empty():
		return false
	if _current_frame < _first_frame or _current_frame > _last_frame:
		return false
	var sprite := get_parent() as AnimatedSprite2D
	if sprite == null or sprite.animation != _animation:
		return false
	if sprite.frame < _first_frame or sprite.frame > _last_frame:
		return false
	var is_run_attack := _animation == &"runattack_fase2"
	return (
		not attack_shape.disabled
		and run_attack_shape.disabled
		and not is_run_attack
	) or (
		not run_attack_shape.disabled
		and attack_shape.disabled
		and is_run_attack
	)


func _get_boss() -> Node2D:
	var ancestor := get_parent() as Node
	while ancestor != null:
		if ancestor.is_in_group("chefe_final") and ancestor.has_method("take_damage"):
			return ancestor as Node2D
		ancestor = ancestor.get_parent()
	return null
