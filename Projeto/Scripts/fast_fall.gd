extends RefCounted

const GRAVITY_MULTIPLIER := 2.5
const INITIAL_SPEED := 250.0
const MAX_SPEED := 1200.0

var _active := false


func reset() -> void:
	_active = false


func apply(
	velocity: Vector2,
	gravity_step: Vector2,
	gravity_multiplier: float,
	initial_speed: float,
	max_speed: float
) -> Vector2:
	if Input.is_action_just_pressed("mover_baixo"):
		_active = true
		velocity.y = maxf(velocity.y, minf(initial_speed, max_speed))
	_active = _active and Input.is_action_pressed("mover_baixo")
	if _active:
		# Limita a aceleração sem frear uma queda que já esteja acima do teto.
		gravity_step.y = minf(gravity_step.y * gravity_multiplier, maxf(max_speed - velocity.y, 0.0))
	return velocity + gravity_step
