extends AnimatableBody2D

@export var DAMAGE := 1
@export var CAR_SPEED := 700.0
@export_group("Pontuação por esquiva")
@export var score_enabled := true
@export_range(0, 99999, 1, "or_greater") var score_points := 50

@onready var front_damage_area: Area2D = $FrontDamageArea
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var tem_esteira := false

func _ready() -> void:
	add_to_group("car_platform")
	animated_sprite.stop()
	animated_sprite.frame = 0
	front_damage_area.monitoring = false
	front_damage_area.body_entered.connect(_on_front_damage_area_body_entered)
	call_deferred("_configure_conveyor_state")
	if score_enabled:
		var passage := ObstaclePass.new()
		passage.name = "ObstaclePass"
		passage.points = score_points
		passage.danger_area = front_damage_area
		passage.clearance_polygon = get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
		add_child(passage)

func _configure_conveyor_state() -> void:
	tem_esteira = get_tree().get_first_node_in_group("esteira") != null
	if tem_esteira:
		animated_sprite.play("Andando")
	else:
		animated_sprite.stop()
		animated_sprite.frame = 0
	front_damage_area.monitoring = tem_esteira

func _physics_process(delta: float) -> void:
	if not tem_esteira:
		return
	global_position.x -= CAR_SPEED * delta

func _on_front_damage_area_body_entered(body: Node2D) -> void:
	if not tem_esteira:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return

	body.call("take_damage", DAMAGE, self)
