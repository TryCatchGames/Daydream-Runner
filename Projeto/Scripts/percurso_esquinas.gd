extends Node2D
## Cada modelo tem um Sprite2D direto chamado Esquina que delimita sua pista.
## As instâncias completas compartilham os recursos gráficos e conservam seus próprios sinais.
signal esquina_alcancada(esquina: Node2D, automatica: bool)

@export_range(1, 64) var ciclos := 1
@export var modelos: Array[PackedScene] = []
@export var linha_de_parada := 800.0
@export var parar_no_fim := false

var distancia := 0.0
var fim := 0.0
var ultima_parada := 0.0
var paradas: Array[Node2D] = []
var _proxima := 0
var _origem_x := 0.0
var _faixas: Array[Rect2] = []

func _ready() -> void:
	_origem_x = position.x
	var estrada: SceneryLoopLayer = get_node("../Estrada")
	# A arte da esquina já contém o asfalto. Ela ocupa a parte final do
	# período medido da estrada, com sua borda direita na emenda nativa.
	var periodo: Rect2 = transform.affine_inverse() * estrada.transform * estrada.get_repeat_bounds()
	var borda := periodo.end.x
	for i in ciclos:
		if modelos.is_empty() or modelos[i % modelos.size()] == null:
			push_error("Configure um modelo de esquina no percurso.")
			return
		var esquina := modelos[i % modelos.size()].instantiate() as Node2D
		var pista := _limites(esquina)
		if pista.size.x > periodo.size.x or pista.size.x <= 0:
			push_error("A pista da esquina deve caber em um período da estrada.")
			esquina.free()
			return
		if i == 0 and borda - pista.end.x <= linha_de_parada + 0.01:
			borda += ceilf((linha_de_parada + 0.01 - borda + pista.end.x) / periodo.size.x) * periodo.size.x
		esquina.position.x = borda - pista.end.x
		add_child(esquina)
		_faixas.append(_faixa_no_percurso(esquina, _limites_com_fachadas(esquina, pista)))
		paradas.append(esquina)
		ultima_parada = esquina.position.x - linha_de_parada
		fim = borda - linha_de_parada
		borda += periodo.size.x
	for esquina: Node2D in $Adicionais.get_children():
		var pista := _limites(esquina)
		var faixa := _faixa_no_percurso(esquina, _limites_com_fachadas(esquina, pista))
		if pista.size.x <= 0 or _faixas.any(func(outra: Rect2) -> bool: return outra.intersects(faixa)):
			push_warning("Esquina adicional %s inválida ou sobreposta. Confira a pista no editor." % esquina.name)
			esquina.process_mode = Node.PROCESS_MODE_DISABLED
			esquina.hide()
			esquina.queue_free()
			continue
		_faixas.append(faixa)
		paradas.append(esquina)
		ultima_parada = maxf(ultima_parada, _centro(esquina) - linha_de_parada)
		fim = maxf(fim, _faixa_no_percurso(esquina, pista).end.x - linha_de_parada)
	paradas.sort_custom(func(a: Node2D, b: Node2D) -> bool: return _centro(a) < _centro(b))

func _limites(esquina: Node2D) -> Rect2:
	var pista := esquina.get_node_or_null("Esquina") as Sprite2D
	if pista == null or pista.texture == null:
		return Rect2()
	var limites := pista.transform * pista.get_rect()
	var base := esquina.transform
	base.origin = Vector2.ZERO
	return base * limites

func _limites_com_fachadas(esquina: Node2D, pista: Rect2) -> Rect2:
	var limites := pista
	for fachada: Sprite2D in esquina.find_children("Fachada*", "Sprite2D", true, false):
		if not fachada.is_visible_in_tree() or fachada.texture == null:
			continue
		var local := esquina.global_transform.affine_inverse() * fachada.global_transform
		var base := esquina.transform
		base.origin = Vector2.ZERO
		limites = limites.merge(base * local * fachada.get_rect())
	return limites

func _centro(esquina: Node2D) -> float:
	return esquina.position.x if esquina.get_parent() == self else ($Adicionais.transform * esquina.position).x

func _faixa_no_percurso(esquina: Node2D, limites: Rect2) -> Rect2:
	limites.position += esquina.position
	var faixa: Rect2 = limites if esquina.get_parent() == self else $Adicionais.transform * limites
	return Rect2(faixa.position.x, 0, faixa.size.x, 1)

func ate_parada() -> float:
	if _proxima == paradas.size():
		return INF
	return maxf(0, _centro(paradas[_proxima]) - linha_de_parada - distancia)

func avancar(passo: float) -> void:
	distancia += passo
	position.x = _origem_x - distancia
	while _proxima < paradas.size() and ate_parada() < 0.00001:
		var esquina := paradas[_proxima]
		_proxima += 1
		esquina_alcancada.emit(esquina, esquina.get_parent() == self)
