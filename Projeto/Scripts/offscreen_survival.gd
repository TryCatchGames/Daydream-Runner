extends Node
## Monitora a saída pela esquerda e mantém o recuo recuperável.

const Player := preload("res://Scripts/player.gd")
const PlayerTutorial := preload("res://Scripts/playerTutorial.gd")
const Indicador := preload("res://Scripts/offscreen_indicator.gd")

@export var ativa := true
@export_range(0.1, 30.0, 0.1, "or_greater") var tempo_maximo := 5.0
## Distância máxima de recuo depois da borda, em unidades do mundo.
@export_range(8.0, 500.0, 1.0, "or_greater") var recuo_maximo := 160.0
@export var jogador: CharacterBody2D
@export var indicador: Indicador
## Usa o quadro atual do sprite e a borda do viewport, com recuo livre.
@export var detectar_sprite_no_viewport := false
## Limites estáveis do corpo, em coordenadas locais do jogador.
@export var silhueta := Rect2(-22, -54, 55, 54)
## Contorno esquerdo da moldura do HUD, em coordenadas da textura, de cima para baixo.
@export var borda_do_vidro := PackedVector2Array([
	Vector2(96, 46), Vector2(81, 68), Vector2(81, 175), Vector2(87, 215),
	Vector2(87, 278), Vector2(93, 315), Vector2(93, 382), Vector2(98, 426),
	Vector2(98, 481), Vector2(105, 510), Vector2(116, 540), Vector2(126, 550), Vector2(145, 560),
])

var tempo_restante := 0.0
var _fora := false
@onready var _moldura := indicador.get_parent() as TextureRect
@onready var _sprite := jogador.get_node("AnimatedSprite2D") as AnimatedSprite2D


func _ready() -> void:
	_limpar()
	set_process(ativa and detectar_sprite_no_viewport)
	set_physics_process(ativa and not detectar_sprite_no_viewport)
	jogador.connect(&"died", desativar)


func desativar() -> void:
	set_process(false)
	set_physics_process(false)
	_limpar()


func _process(delta: float) -> void:
	_atualizar(delta)


func _physics_process(delta: float) -> void:
	_atualizar(delta)


func _atualizar(delta: float) -> void:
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

	if detectar_sprite_no_viewport:
		if not _sprite_fora_da_tela():
			_limpar()
			return
	else:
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
	if tempo_restante == 0.0 or (not detectar_sprite_no_viewport and is_zero_approx(tempo_restante)):
		_derrotar_jogador()


func _sprite_fora_da_tela() -> bool:
	if not _sprite.visible:
		return false
	var transformacao := _sprite.get_global_transform_with_canvas()
	var limites := Rect2(transformacao.origin, Vector2.ZERO)
	var quadros := _sprite.sprite_frames
	if quadros != null and quadros.get_frame_count(_sprite.animation) > 0:
		var textura := quadros.get_frame_texture(_sprite.animation, _sprite.frame)
		if textura != null:
			var tamanho := Vector2(textura.get_size())
			var origem := _sprite.offset - tamanho * 0.5 if _sprite.centered else _sprite.offset
			limites = transformacao * Rect2(origem, tamanho)
	return limites.end.x <= get_viewport().get_visible_rect().position.x


func _derrotar_jogador() -> void:
	if jogador is Player:
		(jogador as Player).die()
	else:
		# Mantém a morte por dano fatal no controlador de tutorial.
		var jogador_tutorial := jogador as PlayerTutorial
		var poderes := jogador_tutorial.get_node("PowerUps") as PlayerPowerUps
		if poderes.is_invincible():
			poderes.clear_effects()
		jogador_tutorial.take_damage(jogador_tutorial.health)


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
