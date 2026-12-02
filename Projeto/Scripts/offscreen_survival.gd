extends Node
## Monitora a saída pela esquerda e mantém o recuo recuperável.

const Player := preload("res://Scripts/player.gd")
const Indicador := preload("res://Scripts/offscreen_indicator.gd")

@export var ativa := true
@export_range(0.1, 30.0, 0.1, "or_greater") var tempo_maximo := 5.0
## Distância máxima de recuo depois da borda, em unidades do mundo.
@export_range(8.0, 500.0, 1.0, "or_greater") var recuo_maximo := 160.0
@export var jogador: Player
@export var indicador: Indicador
## Limites estáveis do corpo, em coordenadas locais do jogador.
@export var silhueta := Rect2(-22, -54, 55, 54)
## Contorno esquerdo do vidro no espaço da textura da moldura, de cima para baixo.
@export var borda_do_vidro: PackedVector2Array

var tempo_restante := 0.0
var _fora := false
@onready var _moldura := indicador.get_parent() as TextureRect


func _ready() -> void:
	_limpar()
	set_physics_process(ativa)
	jogador.died.connect(desativar)


func desativar() -> void:
	set_physics_process(false)
	_limpar()


func _physics_process(delta: float) -> void:
	var viewport_para_moldura := _moldura.get_global_transform_with_canvas().affine_inverse()
	var jogador_na_moldura := viewport_para_moldura * jogador.get_global_transform_with_canvas()
	var corpo := jogador_na_moldura * silhueta
	var viewport_local := viewport_para_moldura * _moldura.get_viewport_rect()
	# A TextureRect da moldura estica a imagem por inteiro.
	var escala_vidro := _moldura.size / _moldura.texture.get_size()
	var topo := maxf(viewport_local.position.y, borda_do_vidro[0].y * escala_vidro.y)
	var base := minf(viewport_local.end.y, borda_do_vidro[-1].y * escala_vidro.y)
	if topo >= base:
		_limpar()
		return

	var topo_corpo := clampf(corpo.position.y, topo, base)
	var base_corpo := clampf(corpo.end.y, topo, base)
	var borda := maxf(viewport_local.position.x, _intervalo_da_borda(topo_corpo, base_corpo, escala_vidro).x)
	if corpo.end.x > borda:
		_limpar()
		return

	# Usa a borda mais à esquerda de toda a janela para o limite de recuo.
	# Assim, saltos e quedas não deslocam horizontalmente o jogador.
	var mundo_na_moldura := viewport_para_moldura * jogador.get_canvas_transform()
	if mundo_na_moldura.x.x > 0.0:
		var limite := maxf(viewport_local.position.x, _intervalo_da_borda(topo, base, escala_vidro).x)
		var excesso := limite - corpo.end.x - recuo_maximo * mundo_na_moldura.x.x
		if excesso > 0.0:
			jogador.global_position.x += excesso / mundo_na_moldura.x.x

	if _fora:
		tempo_restante = maxf(tempo_restante - delta, 0.0)
	else:
		_fora = true
		indicador.show()

	# Mantém também a seta e a barra do lado de dentro da curva da moldura.
	var altura := jogador_na_moldura * silhueta.get_center()
	var faixa := indicador.faixa_vertical(altura.y, topo, base)
	var esquerda := maxf(viewport_local.position.x,
			_intervalo_da_borda(faixa.x, faixa.y, escala_vidro).y)
	indicador.atualizar(esquerda, faixa.x, tempo_restante, tempo_maximo)
	if is_zero_approx(tempo_restante):
		jogador.die()


func _limpar() -> void:
	_fora = false
	tempo_restante = tempo_maximo
	indicador.hide()


func _x_do_vidro(y: float, escala_vidro: Vector2) -> float:
	var y_textura := y / escala_vidro.y
	for i in range(1, borda_do_vidro.size()):
		var fim := borda_do_vidro[i]
		if y_textura <= fim.y:
			var inicio := borda_do_vidro[i - 1]
			var proporcao := inverse_lerp(inicio.y, fim.y, y_textura)
			return lerpf(inicio.x, fim.x, clampf(proporcao, 0.0, 1.0)) * escala_vidro.x
	return borda_do_vidro[-1].x * escala_vidro.x


func _intervalo_da_borda(topo: float, base: float, escala_vidro: Vector2) -> Vector2:
	var x_topo := _x_do_vidro(topo, escala_vidro)
	var x_base := _x_do_vidro(base, escala_vidro)
	var intervalo := Vector2(minf(x_topo, x_base), maxf(x_topo, x_base))
	for ponto in borda_do_vidro:
		var y := ponto.y * escala_vidro.y
		if y > topo and y < base:
			var x := ponto.x * escala_vidro.x
			intervalo = Vector2(minf(intervalo.x, x), maxf(intervalo.y, x))
	return intervalo
