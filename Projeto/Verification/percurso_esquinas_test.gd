extends SceneTree

const IDA := preload("res://Scenes/Fases/Level_1.tscn")
const VOLTA := preload("res://Scenes/Fases/Level_4.tscn")
var falhas := 0

func _initialize() -> void:
	testar.call_deferred()

func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)

func testar() -> void:
	for modelo in ["volta", "avenida", "bairro", "ida"]:
		var cena := load("res://Scenes/Outros/esquina_%s.tscn" % modelo) as PackedScene
		var esquina := cena.instantiate()
		var profundidade := esquina.get_node_or_null("Profundidade") as Sprite2D
		conferir(profundidade != null and profundidade.get_index() == 0
				and profundidade.get_child_count() == 0 and profundidade.get_script() == null,
				"sprite de profundidade salvo atrás da pista no modelo %s" % modelo)
		esquina.free()
	for exemplo in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(3, 2), Vector2i(5, 1)]:
		var fase = IDA.instantiate()
		var esteira = fase.get_node("Esteira")
		var percurso = esteira.get_node("Percurso")
		percurso.ciclos = exemplo.x
		for i in exemplo.y:
			var extra = percurso.modelos[0].instantiate()
			extra.position.x = 5500 + i * 4000
			percurso.get_node("Adicionais").add_child(extra)
		root.add_child(fase)
		var carros = fase.get_node("Carros").get_children()
		var coleta = fase.get_node("Invincibility")
		var sinais: Array[bool] = []
		percurso.esquina_alcancada.connect(func(esquina: Node2D, auto: bool) -> void:
			sinais.append(auto)
			conferir(absf(percurso.to_local(esquina.global_position).x - percurso.distancia - percurso.linha_de_parada) < 0.05, "linha de chegada"))
		esteira.set_scrolling_enabled(true)
		var estrada = esteira.get_node("Estrada")
		var periodo: Rect2 = percurso.transform.affine_inverse() * estrada.transform * estrada.get_repeat_bounds()
		for i in exemplo.x:
			var esquina = percurso.get_child(i + 1)
			var pista = esquina.get_node("Esquina")
			var bounds: Rect2 = esquina.transform * pista.transform * pista.get_rect()
			conferir(absf(bounds.end.x - periodo.end.x - i * periodo.size.x) < 0.04, "emenda estrutural")
		for i in exemplo.x + exemplo.y + 2:
			esteira._physics_process(10000)
		conferir(sinais.count(true) == exemplo.x and sinais.count(false) == exemplo.y, str(exemplo))
		conferir(not esteira.scrolling_enabled and is_equal_approx(percurso.distancia, percurso.fim), "última esquina")
		conferir(carros == fase.get_node("Carros").get_children() and coleta == fase.get_node("Invincibility"), "eventos independentes")
		fase.free()
	# Uma parada manual seguida de dois ciclos testa a progressão com contagem diferente de três.
	var volta = VOLTA.instantiate()
	var rota = volta.get_node("Esteira/Percurso")
	rota.ciclos = 2
	var adicional = rota.modelos[0].instantiate()
	adicional.position.x = 5800
	rota.get_node("Adicionais").add_child(adicional)
	root.add_child(volta)
	for i in 3:
		volta.esteira._physics_process(1000)
		conferir(volta.em_batalha and volta.esquina_atual == rota.paradas[i], "semáforo funcional")
		conferir(volta.esteira.get_scroll_speed() == 0, "parada durante o combate")
		var pista: Sprite2D = volta.esquina_atual.get_node("Esquina")
		var faixa: Rect2 = pista.global_transform * pista.get_rect()
		var estrada: SceneryLoopLayer = volta.esteira.get_node("Estrada")
		var reta: Rect2 = estrada.global_transform * estrada.get_repeat_bounds()
		conferir(absf(faixa.end.y - reta.end.y) < 0.02 and pista.material is ShaderMaterial,
				"pista da esquina integrada ao nível da reta")
		var fachadas: Node2D = volta.esteira.fachadas.get_node("FachadasVisiveis")
		var abertura := Vector2(pista.global_position.x - 145.0, pista.global_position.x + 145.0)
		for frente: Sprite2D in fachadas.find_children("*", "Sprite2D", true, false):
			var fachada: Rect2 = frente.global_transform * frente.get_rect()
			conferir(fachada.end.x <= abertura.x or fachada.position.x >= abertura.y,
					"fachada inteira fora da travessa")
		var visiveis := fachadas.find_children("*", "Sprite2D", true, false)
		visiveis.append_array(volta.esquina_atual.find_children("Fachada*", "Sprite2D", true, false))
		visiveis = visiveis.filter(func(sprite: Sprite2D) -> bool: return sprite.texture != null)
		visiveis.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool: return a.global_position.x < b.global_position.x)
		for j in range(1, visiveis.size()):
			conferir(visiveis[j - 1].texture != visiveis[j].texture, "fachadas vizinhas usam texturas distintas")
		var profundidade: Sprite2D = volta.esquina_atual.get_node("Profundidade")
		conferir(profundidade.position.is_equal_approx(Vector2(0, 468.61))
				and absf(profundidade.global_position.y - faixa.position.y) < 0.05,
				"posição editada do sprite coincide com o ponto de fuga durante a parada")
		volta._physics_process(volta.restante + 0.1)
	conferir(volta.ciclos_concluidos == 2 and volta.indice == 3, "reta final após dois ciclos")
	volta.free()
	print("PERCURSO_ESQUINAS: ", falhas, " falhas")
	quit(1 if falhas else 0)
