extends SceneTree

const POSTE_CAIDO := preload("res://Scenes/Outros/poste_caido.tscn")
const SHADER_ALERTA := preload("res://Shaders/poste_alerta.gdshader")
const SCRIPT_ALERTA := preload("res://Scripts/poste_caido_visual.gd")

const TINTA_BRANCA := Color(1.0, 1.0, 1.0, 0.9)
const TINTA_VERMELHA := Color(1.0, 0.02, 0.02, 0.9)
const TINTA_ORIGINAL := Color(1.0, 1.0, 1.0, 0.0)

var falhas := 0


func _initialize() -> void:
	testar.call_deferred()


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)


func conferir_tinta(material: ShaderMaterial, esperada: Color, mensagem: String) -> void:
	var atual := material.get_shader_parameter("flash_tint") as Color
	conferir(atual.is_equal_approx(esperada), mensagem)


func aguardar(segundos: float) -> void:
	await create_timer(segundos).timeout


func testar() -> void:
	var poste := POSTE_CAIDO.instantiate() as Area2D
	root.add_child(poste)
	var sprite := poste.get_node("Poste") as Sprite2D
	var colisao := poste.get_node("CollisionShape2D") as CollisionShape2D
	var material := sprite.material as ShaderMaterial

	conferir(sprite.texture.resource_path == "res://Sprites/cenario/poste_quebrado1.png",
			"a textura original do poste continua em uso")
	conferir(sprite.get_script() == SCRIPT_ALERTA, "o ciclo visual pertence somente ao sprite do poste")
	conferir(material != null and material.shader == SHADER_ALERTA,
			"o sprite usa o shader de tintura preservando a textura")
	conferir(SHADER_ALERTA.code.contains("texture(TEXTURE, UV)")
			and SHADER_ALERTA.code.contains("original.a"),
			"a amostragem preserva os pixels transparentes da textura")
	if material == null:
		poste.queue_free()
		print("POSTE_ALERTA: ", falhas, " falhas")
		quit(1)
		return
	conferir(material.resource_local_to_scene, "cada poste mantém seu próprio estado de flash")
	conferir(sprite.position.is_equal_approx(Vector2.ZERO) and is_equal_approx(sprite.rotation, -1.46)
			and sprite.scale.is_equal_approx(Vector2(0.48, 0.48)),
			"posição, rotação e escala originais são preservadas")
	conferir(is_equal_approx(colisao.rotation, 0.11) and colisao.shape is RectangleShape2D
			and (colisao.shape as RectangleShape2D).size.is_equal_approx(Vector2(158.0, 18.0)),
			"a colisão original permanece intacta")
	conferir(poste.get_script() == null and poste.get_child_count() == 2,
			"o root e a estrutura de colisão não recebem comportamento novo")

	await aguardar(0.05)
	conferir_tinta(material, TINTA_BRANCA, "o ciclo começa com um flash branco")
	await aguardar(0.13)
	conferir_tinta(material, TINTA_ORIGINAL, "o primeiro flash branco termina após 0,15 s")
	await aguardar(0.13)
	conferir_tinta(material, TINTA_BRANCA, "o segundo flash branco aparece")
	await aguardar(0.16)
	conferir_tinta(material, TINTA_VERMELHA, "os flashes vermelhos seguem imediatamente os brancos")
	await aguardar(0.16)
	conferir_tinta(material, TINTA_ORIGINAL, "o intervalo entre os flashes vermelhos retorna à cor original")
	await aguardar(0.13)
	conferir_tinta(material, TINTA_VERMELHA, "o segundo flash vermelho aparece")
	await aguardar(0.17)
	conferir_tinta(material, TINTA_ORIGINAL, "o sprite retorna à cor original após os flashes")
	await aguardar(1.38)
	conferir_tinta(material, TINTA_ORIGINAL, "o período de repouso mantém a cor original")
	await aguardar(0.13)
	conferir_tinta(material, TINTA_BRANCA, "o ciclo reinicia continuamente")

	poste.queue_free()
	print("POSTE_ALERTA: ", falhas, " falhas")
	quit(1 if falhas else 0)
