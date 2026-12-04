extends Area2D

@export var speed := 320.0
@export var damage := 1

var direction := Vector2.RIGHT
var acertou_jogador := false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	sprite.flip_h = direction.x > 0.0
	var orientacao_base := 0.0 if sprite.flip_h else PI
	sprite.rotation = wrapf(direction.angle() - orientacao_base, -PI, PI)
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(6.0, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if acertou_jogador or not body.is_in_group("player"):
		return
	if not body.has_method("take_damage"):
		return
	acertou_jogador = true
	body.call("take_damage", damage, self)
	queue_free()
