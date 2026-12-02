extends Control
## Indicador de HUD. Recebe o tempo da mecânica de sobrevivência.

@export_range(0.0, 60.0, 1.0, "or_greater") var margem_esquerda := 10.0
@export_range(0.0, 30.0, 0.1, "or_greater") var inicio_urgencia := 1.0
@export var barra_verde := Color("#79e29f")
@export var barra_amarela := Color("#ffcc69")
@export var barra_vermelha := Color("#ff6476")

@onready var _cabeca: TextureRect = $Cabeca
@onready var _contorno: Polygon2D = $Contorno
@onready var _trilho: ColorRect = $Trilho
@onready var _barra: ColorRect = $Trilho/Barra


func faixa_vertical(altura: float, topo: float, base: float) -> Vector2:
	var altura_total := size.y * scale.y
	var centro := _cabeca.get_rect().get_center().y * scale.y
	var inicio := clampf(altura - centro, topo, maxf(topo, base - altura_total))
	return Vector2(inicio, inicio + altura_total)


func atualizar(esquerda: float, topo: float, restante: float, total: float) -> void:
	position = Vector2(ceilf(esquerda + margem_esquerda), topo)
	var proporcao := restante / total
	_barra.size.x = _trilho.size.x * proporcao
	if proporcao > 0.6:
		_barra.color = barra_verde
	elif proporcao > 0.2:
		_barra.color = barra_amarela
	else:
		_barra.color = barra_vermelha

	var pulsacao := 1.0
	if restante <= inicio_urgencia:
		pulsacao = 0.84 + 0.16 * cos(restante * TAU * 3.0)
	_contorno.modulate.a = pulsacao
	_barra.modulate.a = pulsacao
