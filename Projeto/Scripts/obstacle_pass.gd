class_name ObstaclePass
extends Node
## Uma passagem por obstáculo. O dono de um loop pode iniciar outra ocorrência.

enum State { WAITING, APPROACHING, CLOSED }

@export var score_enabled := true
@export_range(0, 99999, 1, "or_greater") var points := 0
@export var danger_area: Area2D
## A extensão da plataforma pode ir além da área que causa dano.
@export var clearance_polygon: CollisionPolygon2D

var _state := State.WAITING
var _obstacle: Node2D
var _player: CharacterBody2D
var _player_shape: CollisionShape2D
var _conveyor: Node
var _shapes: Array[Shape2D] = []
var _shape_offsets: Array[Transform2D] = []
var _local_bounds: Rect2
var _previous_obstacle: Transform2D
var _previous_player: Transform2D


func _ready() -> void:
	process_physics_priority = 100
	_obstacle = get_parent() as Node2D
	if _obstacle == null or danger_area == null:
		set_physics_process(false)
		return
	var area_offset := _obstacle.global_transform.affine_inverse() * danger_area.global_transform
	for owner: int in danger_area.get_shape_owners():
		if danger_area.is_shape_owner_disabled(owner):
			continue
		var offset := area_offset * danger_area.shape_owner_get_transform(owner)
		for index in danger_area.shape_owner_get_shape_count(owner):
			var shape := danger_area.shape_owner_get_shape(owner, index)
			var bounds := offset * shape.get_rect()
			_local_bounds = bounds if _shapes.is_empty() else _local_bounds.merge(bounds)
			_shapes.append(shape)
			_shape_offsets.append(offset)
	if clearance_polygon != null:
		var offset := _obstacle.global_transform.affine_inverse() * clearance_polygon.global_transform
		for point in clearance_polygon.polygon:
			_local_bounds = _local_bounds.expand(offset * point)
	danger_area.body_entered.connect(_on_danger_entered)
	if not _bind_player() or not _is_running():
		return
	_start_approach()


## Chame depois de reposicionar um obstáculo reaproveitado para uma nova volta real.
func begin_occurrence() -> void:
	_state = State.WAITING
	set_physics_process(score_enabled and points > 0 and not _shapes.is_empty())
	if _bind_player() and _is_running():
		_start_approach()


func get_world_bounds() -> Rect2:
	return _obstacle.global_transform * _local_bounds


func _bind_player() -> bool:
	if not is_instance_valid(_conveyor):
		_conveyor = get_tree().get_first_node_in_group("esteira")
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
		if _player != null:
			_player_shape = _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return is_instance_valid(_player_shape) and _player_shape.shape != null


func _is_running() -> bool:
	return (
		is_instance_valid(_conveyor) and _conveyor.call("get_scroll_speed") > 0.0
		and _player.is_physics_processing() and _player.get("tem_esteira") == true
		and not _player.is_queued_for_deletion()
	)


func _start_approach() -> void:
	var player_bounds := _player_shape.global_transform * _player_shape.shape.get_rect()
	if get_world_bounds().position.x < player_bounds.end.x:
		_close()
		return
	_state = State.APPROACHING
	_previous_obstacle = _obstacle.global_transform
	_previous_player = _player_shape.global_transform


func _physics_process(_delta: float) -> void:
	if not score_enabled or points <= 0 or _shapes.is_empty() or _obstacle.is_queued_for_deletion():
		_close()
		return
	if not _bind_player() or not _is_running():
		if _state == State.APPROACHING:
			_close()
		return
	if _state == State.WAITING:
		_start_approach()
		return

	var obstacle_now := _obstacle.global_transform
	var player_now := _player_shape.global_transform
	var shape := _player_shape.shape
	var bounds_before := _previous_obstacle * _local_bounds
	var bounds_now := obstacle_now * _local_bounds
	var player_before := _previous_player * shape.get_rect()
	var player_bounds := player_now * shape.get_rect()

	# Testa o movimento relativo antes de premiar, inclusive uma travessia
	# que começou e terminou fora da área no mesmo passo de física.
	if (
		minf(player_before.position.x - bounds_before.end.x, player_bounds.position.x - bounds_now.end.x) <= 0.0
		and maxf(player_before.end.x - bounds_before.position.x, player_bounds.end.x - bounds_now.position.x) >= 0.0
		and _touched_danger(shape, player_now, obstacle_now)
	):
		_close()
		return

	if player_bounds.position.x > bounds_now.end.x:
		_close()
		var player_on_screen := _player_shape.get_global_transform_with_canvas() * shape.get_rect()
		var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
		if score != null and _player.get_viewport_rect().intersects(player_on_screen):
			score.award(&"obstacle_cleared", points)
		return
	_previous_obstacle = obstacle_now
	_previous_player = player_now


func _touched_danger(player_shape: Shape2D, player_now: Transform2D, obstacle_now: Transform2D) -> bool:
	var relative_motion := player_now.origin - _previous_player.origin - (obstacle_now.origin - _previous_obstacle.origin)
	for index in _shapes.size():
		var danger := _previous_obstacle * _shape_offsets[index]
		if player_shape.collide_with_motion(_previous_player, relative_motion, _shapes[index], danger, Vector2.ZERO):
			return true
		if player_shape.collide(player_now, _shapes[index], obstacle_now * _shape_offsets[index]):
			return true
	return false


func _on_danger_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_close()


func _close() -> void:
	_state = State.CLOSED
	set_physics_process(false)
