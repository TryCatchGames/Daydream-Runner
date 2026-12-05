class_name BossFinalHitbox
extends Area2D

@onready var attack_shape: CollisionShape2D = $AttackShape
@onready var run_attack_shape: CollisionShape2D = $RunAttackShape

var _animation: StringName = &""
var _damage := 0
var _first_frame := 0
var _last_frame := -1
var _active_window := false
var _hit_targets: Dictionary = {}

signal player_hit(player: Node2D)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = false
	body_entered.connect(_on_body_entered)


func begin_attack(animation_name: StringName, damage: int, first_frame: int, last_frame: int, hitbox_size: Vector2) -> void:
	_animation = animation_name
	_damage = damage
	_first_frame = first_frame
	_last_frame = last_frame
	_hit_targets.clear()
	_set_shape_size(hitbox_size)
	_set_active(false)


func update_frame(frame: int) -> void:
	if _animation.is_empty():
		return
	_set_active(frame >= _first_frame and frame <= _last_frame)


func deactivate() -> void:
	_animation = &""
	_damage = 0
	_set_active(false)


func set_facing(look_left: bool, offset: Vector2) -> void:
	var forward := -1.0 if look_left else 1.0
	var shape_position := Vector2(absf(offset.x) * forward, offset.y)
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
	if not _active_window or not monitoring:
		return
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not _active_window or not monitoring or _damage <= 0:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var body_id := body.get_instance_id()
	if _hit_targets.has(body_id):
		return
	_hit_targets[body_id] = true
	body.call("take_damage", _damage, get_parent())
	player_hit.emit(body)
