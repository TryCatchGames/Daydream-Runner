extends "res://Scripts/esteira.gd"
## Movimento da cena Tutorial avulsa, que possui uma única faixa fixa.

const LARGURA_ESTEIRA = 8865.0

func _physics_process(delta: float) -> void:
	position.x -= get_scroll_speed() * delta

	if position.x <= -LARGURA_ESTEIRA:
		position.x += LARGURA_ESTEIRA
