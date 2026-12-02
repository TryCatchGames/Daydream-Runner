extends Node2D
## Composição em coordenadas da esteira. Esquinas têm intervalos fixos em X.
const ENCAIXE := preload("res://Shaders/esquina_encaixe.gdshader")
const LINHAS_ESQUINA := Vector4(0.40393013, 0.54148472, 0.77074236, 0.81659389)

var _estrada: SceneryLoopLayer
var _fachadas: SceneryLoopLayer
var _pecas: Array[Dictionary] = []
var _grupos: Array[Dictionary] = []
var _pistas: Array[Vector2] = []
var _quadras: Array[Dictionary] = []
var _frentes := {}
var _fachadas_visiveis: Node2D
var _aberturas := {}
var _periodo: Rect2
var _periodo_fachadas: Rect2
var _distancia := 0.0
var _pista_compativel := true


func configurar(estrada: SceneryLoopLayer, fachadas: SceneryLoopLayer, percurso: Node2D) -> void:
	_estrada = estrada
	_fachadas = fachadas
	_periodo = estrada.transform * estrada.get_repeat_bounds()
	var conteudo := estrada.runtime_renderer.get_node("Conteudo")
	_medir_pista(conteudo, estrada.transform, estrada.self_modulate)
	if _pecas.is_empty() or not _pista_compativel:
		push_warning("A integração de esquinas requer sprites de estrada alinhados aos eixos.")
		_pecas.clear()
		return
	if is_instance_valid(fachadas) and is_instance_valid(fachadas.runtime_renderer):
		_medir_fachadas()

	var reservas: Array[Dictionary] = []
	for esquina: Node2D in percurso.paradas:
		var pista := esquina.get_node("Esquina") as Sprite2D
		# O sprite marca o intervalo de pista. As fachadas podem ocupar mais largura.
		var faixa := _rect_na_esteira(pista, pista.get_rect())
		var material_original := pista.material as ShaderMaterial
		var material_esquina := material_original.duplicate() as ShaderMaterial if material_original != null and material_original.shader == ENCAIXE else ShaderMaterial.new()
		material_esquina.shader = ENCAIXE
		var parametros: Variant = material_esquina.get_shader_parameter("linhas_esquina")
		var linhas: Vector4 = parametros if parametros is Vector4 else LINHAS_ESQUINA
		var abertura := _medir_abertura(pista.texture, linhas.x)
		var reserva := Rect2(faixa.position.x + abertura.x * faixa.size.x, faixa.position.y, (abertura.y - abertura.x) * faixa.size.x, faixa.size.y)
		var frentes: Array[Sprite2D] = []
		for fachada: Sprite2D in esquina.find_children("Fachada*", "Sprite2D", true, false):
			if fachada.visible and fachada.texture != null:
				reserva = reserva.merge(_rect_na_esteira(fachada, fachada.get_rect()))
				frentes.append(fachada)
		frentes.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.global_position.x < b.global_position.x)
		_encaixar_pista(pista, faixa, material_esquina, linhas.x, abertura)
		_pistas.append(Vector2(faixa.position.x, faixa.end.x))
		reservas.append({"inicio": reserva.position.x, "fim": reserva.end.x,
			"primeira": frentes.front().texture if not frentes.is_empty() else null,
			"ultima": frentes.back().texture if not frentes.is_empty() else null})
	_estrada.runtime_renderer.hide()

	if _grupos.is_empty():
		return
	_fachadas.runtime_renderer.hide()
	_fachadas_visiveis = Node2D.new()
	_fachadas_visiveis.name = "FachadasVisiveis"
	_fachadas.add_child(_fachadas_visiveis)
	reservas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.inicio < b.inicio)
	var inicio := minf(_periodo_fachadas.position.x, 0.0)
	# A primeira quadra começa sem uma fachada de esquina à esquerda.
	var anterior: Texture2D = null
	for reserva in reservas:
		if reserva.inicio > inicio:
			_adicionar_quadra(inicio, reserva.inicio, anterior, reserva.primeira)
		if reserva.fim > inicio:
			inicio = reserva.fim
			anterior = reserva.ultima
	_adicionar_quadra(inicio, INF, anterior, null)


func _rect_na_esteira(item: Node2D, rect: Rect2) -> Rect2:
	return get_parent().global_transform.affine_inverse() * item.global_transform * rect


func _medir_abertura(textura: Texture2D, topo_calcada: float) -> Vector2:
	var chave := "%d/%s" % [textura.get_instance_id(), topo_calcada]
	if _aberturas.has(chave):
		return _aberturas[chave]
	var imagem := textura.get_image()
	if imagem == null or imagem.is_empty():
		return Vector2(0.35, 0.65)
	if imagem.is_compressed() and imagem.decompress() != OK:
		return Vector2(0.35, 0.65)
	var largura := imagem.get_width()
	# A linha logo acima da calçada frontal contém apenas a rua transversal.
	var linha := clampi(roundi(topo_calcada * imagem.get_height()) - 2, 0, imagem.get_height() - 1)
	var esquerda := 0
	var direita := largura - 1
	while esquerda < direita and imagem.get_pixel(esquerda, linha).a < 0.5:
		esquerda += 1
	while direita > esquerda and imagem.get_pixel(direita, linha).a < 0.5:
		direita -= 1
	var abertura := Vector2(esquerda, direita + 1) / largura
	_aberturas[chave] = abertura
	return abertura


func _medir_pista(grupo: Node, transformacao: Transform2D, cor: Color) -> void:
	for item: CanvasItem in grupo.get_children():
		if not item.visible:
			continue
		if not item is Node2D:
			_pista_compativel = false
			continue
		var local := transformacao * (item as Node2D).transform
		var tinta := cor * item.modulate
		if item is Sprite2D and item.texture != null:
			if not is_zero_approx(local.x.y) or not is_zero_approx(local.y.x) or local.x.x <= 0 or local.y.y <= 0 or item.flip_h or item.flip_v:
				_pista_compativel = false
				continue
			var origem: Rect2 = item.get_rect()
			origem.position = item.region_rect.position if item.region_enabled else Vector2.ZERO
			origem.position += origem.size * Vector2(item.frame_coords)
			_pecas.append({"rect": local * item.get_rect(), "origem": origem, "textura": item.texture, "cor": tinta * item.self_modulate})
		else:
			_medir_pista(item, local, tinta)


func _medir_fachadas() -> void:
	_periodo_fachadas = _fachadas.transform * _fachadas.get_repeat_bounds()
	for entrada in _fachadas.get_runtime_segments():
		var modelo: Node2D = entrada.node
		var sprites: Array[Node] = modelo.find_children("*", "Sprite2D", true, false)
		if modelo is Sprite2D:
			sprites.push_front(modelo)
		sprites = sprites.filter(func(sprite: Sprite2D) -> bool: return sprite.visible and sprite.texture != null)
		sprites.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.global_position.x < b.global_position.x)
		_grupos.append({"modelo": modelo, "rect": _fachadas.transform * entrada.rect,
			"primeira": sprites.front().texture if not sprites.is_empty() else null,
			"ultima": sprites.back().texture if not sprites.is_empty() else null})


func _adicionar_quadra(inicio: float, fim: float, anterior: Texture2D, seguinte: Texture2D) -> void:
	# Encaixa apenas grupos inteiros. A folga da última repetição é distribuída
	# entre as peças de todo o trecho, preservando tamanhos e a ordem artística.
	var largura := _periodo_fachadas.size.x
	var extensao := fim - inicio
	var voltas := 0
	var quantidade := -1
	var ocupado := largura
	if is_finite(extensao):
		voltas = floori(extensao / largura)
		quantidade = voltas * _grupos.size()
		ocupado = voltas * largura
		for grupo in _grupos:
			var borda: float = voltas * largura + grupo.rect.end.x - _periodo_fachadas.position.x
			if borda > extensao:
				break
			quantidade += 1
			ocupado = maxf(ocupado, borda)
	_quadras.append({"inicio": inicio, "fim": fim, "quantidade": quantidade,
		"espaco": (extensao - ocupado) / maxf(1, quantidade - 1) if quantidade > 1 else 0.0,
		"trocas": _planejar_fachadas(quantidade, anterior, seguinte)})


func _planejar_fachadas(quantidade: int, anterior: Texture2D, seguinte: Texture2D) -> Array[Texture2D]:
	var trocas: Array[Texture2D] = []
	var periodo := _grupos.size()
	if periodo == 0:
		return trocas
	var total := quantidade if quantidade >= 0 else periodo * 2
	# O histórico começa apenas com a fachada anterior, quando houver.
	var penultima: Texture2D = null
	var antepenultima: Texture2D = null
	# A primeira textura do ciclo repetido é conhecida ao planejar sua entrada.
	var inicio_repeticao: Texture2D = null
	var avisou := false
	for i in total:
		var grupo := _grupos[i % periodo]
		var proxima: Texture2D = _grupos[(i + 1) % periodo].primeira
		if i == total - 1:
			proxima = seguinte if quantidade >= 0 else inicio_repeticao
		var repete: bool = (anterior != null and grupo.primeira == anterior) or (proxima != null and grupo.ultima == proxima)
		var alterna: bool = grupo.primeira != null and grupo.primeira == penultima and anterior == antepenultima
		var troca: Texture2D
		if repete or alterna:
			troca = _alternativa(grupo.modelo, anterior, penultima, proxima)
		var ultimo := i == total - 1
		if troca == null and repete and not ultimo:
			# A próxima peça ainda pode variar. Os limites da esquina são fixos.
			troca = _alternativa(grupo.modelo, anterior, penultima, null)
		var conflito: bool = (anterior != null and grupo.primeira == anterior) or (ultimo and proxima != null and grupo.ultima == proxima)
		if troca == null and conflito and not avisou:
			push_warning("Uma quadra tem fachadas consecutivas sem alternativa compatível com o encaixe.")
			avisou = true
		trocas.append(troca)
		if i == periodo:
			inicio_repeticao = troca if troca != null else grupo.primeira
		antepenultima = penultima
		penultima = anterior
		anterior = troca if troca != null else grupo.ultima
	return trocas


func _alternativa(modelo: Node2D, anterior: Texture2D, penultima: Texture2D, proxima: Texture2D) -> Texture2D:
	if not _fachada_simples(modelo):
		return null
	var sprite := modelo as Sprite2D
	var original := sprite.texture.get_size()
	var melhor: Texture2D
	var menor_diferenca := INF
	for grupo in _grupos:
		var candidata: Texture2D = grupo.primeira
		if candidata == null or candidata in [sprite.texture, anterior, proxima] or not _fachada_simples(grupo.modelo):
			continue
		var tamanho := candidata.get_size()
		var escala := original.x / tamanho.x
		var altura := tamanho.y * escala / original.y
		if altura < 0.70 or altura > 1.35:
			continue
		var diferenca := absf(log(altura)) + absf(log(escala)) * 0.35
		if candidata == penultima:
			diferenca += 1.0
		if diferenca < menor_diferenca:
			melhor = candidata
			menor_diferenca = diferenca
	return melhor


func _fachada_simples(modelo: Node2D) -> bool:
	return modelo is Sprite2D and modelo.texture != null and modelo.get_child_count() == 0 \
		and not modelo.region_enabled and modelo.hframes == 1 and modelo.vframes == 1 \
		and is_zero_approx(modelo.rotation)


func _ajustar_fachada(frente: Sprite2D, textura: Texture2D) -> void:
	var original := frente.transform * frente.get_rect()
	var proporcao := frente.texture.get_width() / float(textura.get_width())
	frente.texture = textura
	frente.scale *= proporcao
	var ajustada := frente.transform * frente.get_rect()
	frente.position += Vector2(original.position.x - ajustada.position.x, original.end.y - ajustada.end.y)


func _peca_em(x: float) -> Dictionary:
	var volta := floorf((x - _periodo.position.x) / _periodo.size.x)
	var base := volta * _periodo.size.x
	for peca in _pecas:
		var rect: Rect2 = peca.rect
		if x >= rect.position.x + base - 0.002 and x < rect.end.x + base + 0.002:
			return {"peca": peca, "x": rect.position.x + base}
	return {"peca": _pecas.front(), "x": _pecas.front().rect.position.x + base}


func _encaixar_pista(pista: Sprite2D, faixa: Rect2, material_esquina: ShaderMaterial, topo_calcada: float, abertura: Vector2) -> void:
	var esquerda := _peca_em(faixa.position.x - 0.01)
	var direita := _peca_em(faixa.end.x + 0.01)
	var rua: Rect2 = esquerda.peca.rect
	for lado in ["entrada", "saida"]:
		var amostra := esquerda if lado == "entrada" else direita
		var peca: Dictionary = amostra.peca
		var origem: Rect2 = peca.origem
		var tamanho: Vector2 = peca.textura.get_size()
		var escala_x: float = origem.size.x / peca.rect.size.x
		var x := origem.position.x + (faixa.position.x - float(amostra.x)) * escala_x
		material_esquina.set_shader_parameter(lado, peca.textura)
		material_esquina.set_shader_parameter("uv_" + lado, Vector4(x / tamanho.x, origem.position.y / tamanho.y, faixa.size.x * escala_x / tamanho.x, origem.size.y / tamanho.y))
		material_esquina.set_shader_parameter("cor_" + lado, peca.cor * _estrada.modulate)
	var altura_travessa := faixa.size.y * topo_calcada
	material_esquina.set_shader_parameter("altura_travessa", altura_travessa / (rua.size.y + altura_travessa))
	material_esquina.set_shader_parameter("abertura", abertura)
	var top := rua.position.y - altura_travessa
	var base: Transform2D = get_parent().global_transform.affine_inverse() * pista.get_parent().global_transform
	pista.scale.y *= (rua.size.y + altura_travessa) / faixa.size.y
	var ajuste := top - _rect_na_esteira(pista, pista.get_rect()).position.y
	pista.position.y += ajuste / base.y.y
	pista.material = material_esquina


func atualizar(distancia: float) -> void:
	_distancia = distancia
	var vista := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	_atualizar_fachadas(vista)
	queue_redraw()


func _atualizar_fachadas(vista: Rect2) -> void:
	if _grupos.is_empty():
		return
	var esquerda := _distancia + vista.position.x
	var direita := _distancia + vista.end.x
	var largura := _periodo_fachadas.size.x
	var ativas := {}
	for i in _quadras.size():
		var quadra := _quadras[i]
		if quadra.fim < esquerda or quadra.inicio > direita:
			continue
		var passo := largura + float(quadra.espaco) * _grupos.size()
		var deslocamento := _parallax_quadra(quadra, esquerda, direita)
		var primeira := maxi(0, floori((esquerda - quadra.inicio - deslocamento) / passo))
		var ultima := floori((direita - quadra.inicio - deslocamento) / passo)
		for volta in range(primeira, ultima + 1):
			for indice in _grupos.size():
				var numero := volta * _grupos.size() + indice
				if quadra.quantidade >= 0 and numero >= quadra.quantidade:
					break
				var grupo := _grupos[indice]
				var origem: float = quadra.inicio + volta * largura + numero * quadra.espaco - _periodo_fachadas.position.x + deslocamento
				if grupo.rect.end.x + origem < esquerda or grupo.rect.position.x + origem > direita:
					continue
				var chave := Vector2i(i, numero)
				var frente: Node2D = _frentes.get(chave)
				if frente == null:
					frente = grupo.modelo.duplicate(0)
					var indice_troca := numero
					if quadra.quantidade < 0 and numero >= _grupos.size():
						indice_troca = _grupos.size() + numero % _grupos.size()
					var troca: Texture2D = quadra.trocas[indice_troca]
					if troca != null:
						_ajustar_fachada(frente, troca)
					frente.set_meta("x_no_trecho", frente.position.x)
					_fachadas_visiveis.add_child(frente)
					_frentes[chave] = frente
				frente.position.x = float(frente.get_meta("x_no_trecho")) + (origem - _distancia) / _fachadas.scale.x
				ativas[chave] = true
	for chave in _frentes.keys():
		if not ativas.has(chave):
			_frentes[chave].free()
			_frentes.erase(chave)


func _parallax_quadra(quadra: Dictionary, esquerda: float, direita: float) -> float:
	# Acompanha a rua junto ao cruzamento. Recupera a fase do parallax no
	# interior da quadra, fora da vista das duas emendas.
	var antes := esquerda - float(quadra.inicio)
	var depois := float(quadra.fim) - direita
	var tamanho := direita - esquerda
	var margem := tamanho * 0.5
	if antes <= margem or depois <= margem:
		return 0.0
	if not is_finite(depois):
		return (1.0 - _fachadas.speed_multiplier) * minf(antes - margem, margem)
	var espaco := antes + depois - 2.0 * margem
	return (1.0 - _fachadas.speed_multiplier) * (espaco / PI) * sin(PI * (antes - margem) / espaco)


func _draw() -> void:
	if _pecas.is_empty():
		return
	var vista := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var inicio := _distancia + vista.position.x
	var fim := _distancia + vista.end.x
	for pista in _pistas:
		if pista.y <= inicio:
			continue
		if pista.x >= fim:
			break
		_desenhar_reta(inicio, pista.x)
		inicio = pista.y
	_desenhar_reta(inicio, fim)


func _desenhar_reta(inicio: float, fim: float) -> void:
	var largura := _periodo.size.x
	for volta in range(floori((inicio - _periodo.position.x) / largura), ceili((fim - _periodo.position.x) / largura)):
		var base := volta * largura
		for peca in _pecas:
			var rect: Rect2 = peca.rect
			var origem: Rect2 = peca.origem
			var esquerda := maxf(inicio, rect.position.x + base)
			var direita := minf(fim, rect.end.x + base)
			if direita <= esquerda:
				continue
			var escala_x := origem.size.x / rect.size.x
			origem.position.x += (esquerda - base - rect.position.x) * escala_x
			origem.size.x = (direita - esquerda) * escala_x
			var destino := Rect2(esquerda - _distancia, rect.position.y, direita - esquerda, rect.size.y)
			draw_texture_rect_region(peca.textura, destino, origem, peca.cor * _estrada.modulate)
