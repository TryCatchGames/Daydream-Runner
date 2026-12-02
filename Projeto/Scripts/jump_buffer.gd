extends RefCounted

const DEFAULT_DURATION := 0.15

# Zero ainda é válido no limite da janela. Um valor negativo indica ausência de comando.
var _remaining := -1.0


func should_jump(pressed: bool, can_jump: bool, duration: float, delta: float) -> bool:
	if duration <= 0.0:
		reset()
		return pressed and can_jump

	# Consome antes de avançar o relógio: o piso já reflete o movimento anterior.
	if can_jump and (pressed or has_pending()):
		reset()
		return true

	if pressed:
		_remaining = duration
	if has_pending():
		_remaining -= delta
		if is_zero_approx(_remaining):
			_remaining = 0.0
		elif _remaining < 0.0:
			reset()
	return false


func has_pending() -> bool:
	return _remaining >= 0.0


func reset() -> void:
	_remaining = -1.0
