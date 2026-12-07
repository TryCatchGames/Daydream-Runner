extends Camera2D

@export_group("Tremor de tela")
@export_range(0.0, 24.0, 0.5, "suffix:px") var intensidade := 10.0
@export_range(1.0, 30.0, 0.5, "suffix:Hz") var frequencia := 12.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var duracao_padrao := 1.0

var _offset_original := Vector2.ZERO
var _shake_duration := 0.0
var _shake_tween: Tween


func _ready() -> void:
	_offset_original = offset


func shake(duracao: float = 0.0) -> void:
	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()
	offset = _offset_original

	var duracao_efetiva := duracao if duracao > 0.0 else duracao_padrao
	_shake_duration = duracao_efetiva
	_shake_tween = create_tween()
	_shake_tween.tween_method(_apply_shake, 1.0, 0.0, duracao_efetiva).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_shake_tween.tween_callback(_restore_offset)


func _apply_shake(intensidade_atual: float) -> void:
	var phase := (1.0 - intensidade_atual) * _shake_duration * TAU * frequencia
	offset = _offset_original + Vector2(
		sin(phase) * intensidade * intensidade_atual,
		sin(phase * 1.31 + 0.6) * intensidade * 0.7 * intensidade_atual
	)


func _restore_offset() -> void:
	offset = _offset_original
	_shake_tween = null
