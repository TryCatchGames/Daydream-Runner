extends Area2D

@export_group("Projétil")
@export_range(1.0, 1200.0, 1.0, "suffix:px/s") var speed := 320.0
@export_range(1, 20, 1) var damage := 1
@export_range(0.0, 40.0, 0.1, "suffix:rad/s") var spin_speed := 9.0
@export_range(0.1, 30.0, 0.1, "suffix:s") var lifetime := 6.0
@export var aim_at_player := true

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var screen_notifier: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var direction := Vector2.RIGHT
var _origin := Vector2.ZERO
var _target_position := Vector2.ZERO
var _horizontal_direction := 1.0
var _shot_configured := false
var _spent := false


func configure_shot(origin: Vector2, target_position: Vector2, horizontal_direction: float) -> void:
	_origin = origin
	_target_position = target_position
	_horizontal_direction = signf(horizontal_direction)
	if is_zero_approx(_horizontal_direction):
		_horizontal_direction = 1.0
	_shot_configured = true


func _ready() -> void:
	add_to_group("enemy_projectile")
	collision_layer = 0
	var player := get_tree().get_first_node_in_group("player") as CollisionObject2D
	if player != null:
		collision_mask = player.collision_layer
	monitoring = true
	body_entered.connect(_on_body_entered)
	screen_notifier.screen_exited.connect(queue_free)
	animated_sprite.play("Osso")
	if _shot_configured:
		global_position = _origin
		var aim := _target_position - _origin if aim_at_player else Vector2(_horizontal_direction, 0.0)
		direction = aim.normalized() if aim.length_squared() > 0.001 else Vector2(_horizontal_direction, 0.0)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	global_position += direction * speed * delta
	animated_sprite.rotation = wrapf(animated_sprite.rotation + spin_speed * delta, -TAU, TAU)


func _on_body_entered(body: Node2D) -> void:
	if _spent or not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	_spent = true
	set_deferred("monitoring", false)
	body.call("take_damage", damage, self)
	queue_free()
