extends RefCounted
## Coordena a apresentação inicial sem alterar as regras da fase.

signal finished

const GameInputService := preload("res://Scripts/game_input.gd")
# Em Katana, Aparecendo tem dois quadros vazios, quatro translúcidos e quatro opacos.
const REFERENCE_FRAME := 1.0 / 12.0

var in_progress := true
var _wait_for_neutral := false


func play(sprite: AnimatedSprite2D, game_input: GameInputService, fade_idle: bool) -> void:
	if not fade_idle:
		sprite.animation_finished.connect(_finish.bind(sprite, game_input), CONNECT_ONE_SHOT)
		sprite.play(&"Aparecendo")
		return

	var normal_opacity := sprite.modulate.a
	sprite.modulate.a = 0.0
	sprite.play(&"Idle")
	# Node.create_tween vincula a animação à pausa e à vida do sprite.
	var tween := sprite.create_tween()
	tween.tween_interval(2.0 * REFERENCE_FRAME)
	tween.tween_property(sprite, "modulate:a", normal_opacity, 4.0 * REFERENCE_FRAME)
	tween.tween_interval(4.0 * REFERENCE_FRAME)
	tween.finished.connect(_finish.bind(sprite, game_input), CONNECT_ONE_SHOT)


func horizontal_direction(game_input: GameInputService) -> float:
	if _wait_for_neutral:
		_wait_for_neutral = _horizontal_is_pressed()
		return 0.0
	return game_input.horizontal_direction()


func _finish(sprite: AnimatedSprite2D, game_input: GameInputService) -> void:
	if not in_progress:
		return
	if sprite.animation == &"Aparecendo":
		sprite.play(&"Idle")
	game_input.discard_pending_gameplay_presses()
	_wait_for_neutral = _horizontal_is_pressed()
	in_progress = false
	finished.emit()


func _horizontal_is_pressed() -> bool:
	return Input.is_action_pressed(&"mover_frente") or Input.is_action_pressed(&"mover_tras")
