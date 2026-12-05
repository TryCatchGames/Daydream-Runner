extends SceneTree

const LUZ_SCRIPT := preload("res://Scripts/luz_fase_2d.gd")
const LUZ_CENA := preload("res://Scenes/Lighting/LuzFase2D.tscn")

const CENAS_FASES := [
	{"nome": "Tutorial", "caminho": "res://Scenes/Fases/Tutorial.tscn", "tarde": false},
	{"nome": "Level_1", "caminho": "res://Scenes/Fases/Level_1.tscn", "tarde": false},
	{"nome": "Level_2", "caminho": "res://Scenes/Fases/Level_2.tscn", "tarde": false},
	{"nome": "BossFight", "caminho": "res://Scenes/Fases/BossFight.tscn", "tarde": false},
	{"nome": "Level_4", "caminho": "res://Scenes/Fases/Level_4.tscn", "tarde": true},
	{"nome": "Level_5", "caminho": "res://Scenes/Fases/Level_5.tscn", "tarde": true},
	{"nome": "FaseBatalha", "caminho": "res://Scenes/Fases/FaseBatalha.tscn", "tarde": true},
]

const AMBIENTE_MANHA := Color(1.0, 0.99, 0.96, 1.0)
const AMBIENTE_TARDE_FASE_4 := Color(1.0, 0.95, 0.89, 1.0)
const AMBIENTE_TARDE_FASE_5 := Color(1.0, 0.92, 0.82, 1.0)

var falhas := 0


func _initialize() -> void:
	testar.call_deferred()


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)


func testar() -> void:
	for fase in CENAS_FASES:
		var pacote := load(fase.caminho) as PackedScene
		conferir(pacote != null, fase.nome + " carrega sem erro")
		if pacote == null:
			continue

		var cena := pacote.instantiate()
		var iluminacao := cena.get_node_or_null("IluminacaoSolar") as Node2D
		var ambiente_esperado: Color = AMBIENTE_MANHA
		var cor_sol_esperada := Color(1.0, 0.93, 0.81, 1.0)
		var energia_esperada := 0.12
		var rotacao_esperada := -20.0
		if fase.nome == "Level_4":
			ambiente_esperado = AMBIENTE_TARDE_FASE_4
			cor_sol_esperada = Color(1.0, 0.84, 0.68, 1.0)
			energia_esperada = 0.14
			rotacao_esperada = 24.0
		elif fase.nome in ["FaseBatalha", "Level_5"]:
			ambiente_esperado = AMBIENTE_TARDE_FASE_5
			cor_sol_esperada = Color(1.0, 0.8, 0.59, 1.0)
			energia_esperada = 0.16
			rotacao_esperada = 30.0
		conferir(iluminacao != null, fase.nome + " contém o componente de iluminação")
		if iluminacao != null:
			conferir(iluminacao.get_script() == LUZ_SCRIPT,
					fase.nome + " reutiliza o mesmo script de configuração")
			conferir(iluminacao.get_node_or_null("Ambiente") is CanvasModulate,
					fase.nome + " configura a luz ambiente no canvas do cenário")
			conferir(iluminacao.get_node_or_null("Sol") is DirectionalLight2D,
					fase.nome + " contém uma luz solar direcional")
			conferir((iluminacao.get("cor_ambiente") as Color).is_equal_approx(ambiente_esperado),
					fase.nome + " usa o preset de período esperado")
			conferir((iluminacao.get("cor_sol") as Color).is_equal_approx(cor_sol_esperada)
					and is_equal_approx(float(iluminacao.get("energia_sol")), energia_esperada)
					and is_equal_approx(float(iluminacao.get("rotacao_sol_graus")), rotacao_esperada),
					fase.nome + " define cor, energia e ângulo solares próprios")
		conferir(cena.get_node_or_null("HUD") is CanvasLayer,
				fase.nome + " mantém a HUD em CanvasLayer independente")
		cena.free()

	var componente := LUZ_CENA.instantiate() as Node2D
	root.add_child(componente)
	await process_frame
	var ambiente := componente.get_node("Ambiente") as CanvasModulate
	var sol := componente.get_node("Sol") as DirectionalLight2D
	conferir(ambiente.color.is_equal_approx(AMBIENTE_MANHA),
			"o componente aplica a cor ambiente configurada")
	conferir(is_equal_approx(sol.energy, 0.12) and is_equal_approx(sol.rotation_degrees, -20.0)
			and is_equal_approx(sol.height, 0.8),
			"o componente aplica energia, rotação e altura do sol")
	conferir(not sol.shadow_enabled, "sombras ficam desativadas sem occluders pixel art")
	componente.queue_free()
	await process_frame
	print("ILUMINACAO_FASES: ", falhas, " falhas")
	quit(1 if falhas else 0)
