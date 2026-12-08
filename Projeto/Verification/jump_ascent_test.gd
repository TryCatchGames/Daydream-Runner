extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/jump_ascent_test.gd.

const PLAYER_SCENES := [
	preload("res://Scenes/Personagens/player.tscn"),
	preload("res://Scenes/Personagens/player_kunai.tscn"),
]
const PHYSICS_FPS := 60

var _falhas := 0
var _verificacoes := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	for cena: PackedScene in PLAYER_SCENES:
		for segundo_pulo in [false, true]:
			var anterior := await _medir(cena, segundo_pulo, true)
			var atual := await _medir(cena, segundo_pulo, false)
			var nome := "%s / %s" % [cena.resource_path.get_file(), "pulo duplo" if segundo_pulo else "pulo inicial"]
			print("%s: %.3f px em %.1f ms -> %.3f px em %.1f ms" % [
				nome, anterior.altura, anterior.quadros * 1000.0 / PHYSICS_FPS,
				atual.altura, atual.quadros * 1000.0 / PHYSICS_FPS])
			_conferir(anterior.altura > 100.0 and atual.velocidade_inicial < anterior.velocidade_inicial,
					nome + " começa com mais velocidade")
			_conferir(absf(atual.altura - anterior.altura) <= 1.0
					and atual.quadros <= anterior.quadros * 0.85, nome + " mantém a altura e antecipa o ápice")
			_conferir(anterior.descida_normal and atual.descida_normal, nome + " desce com a gravidade normal")
		await _verificar_teto(cena)
	print("JUMP_ASCENT: %d verificações, %d falhas" % [_verificacoes, _falhas])
	quit(1 if _falhas else 0)


func _medir(cena: PackedScene, segundo_pulo: bool, usar_fator_original: bool) -> Dictionary:
	var jogador := await _montar(cena)
	if usar_fator_original:
		jogador.set("jump_ascent_multiplier", 1.0)
	if segundo_pulo:
		Input.action_press(&"pular")
		await process_frame
		Input.action_release(&"pular")
		for _quadro in 9:
			await process_frame

	var origem: float = jogador.position.y
	var apice := origem
	var quadros := 0
	var velocidade_inicial := 0.0
	Input.action_press(&"pular")
	for quadro in range(1, 60):
		await process_frame
		var y: float = jogador.position.y
		if y < apice:
			if quadros == 0:
				velocidade_inicial = jogador.velocity.y
				Input.action_release(&"pular")
			apice = y
			quadros = quadro
		if quadros > 0 and jogador.velocity.y >= 0.0:
			break
	Input.action_release(&"pular")

	var descida_normal: bool = jogador.velocity.y >= 0.0
	for _quadro in 8:
		var anterior: float = jogador.velocity.y
		var gravidade: float = jogador.get_gravity().y / PHYSICS_FPS
		await process_frame
		descida_normal = descida_normal and is_equal_approx(jogador.velocity.y, anterior + gravidade)
	jogador.get_parent().queue_free()
	await process_frame
	return {"altura": origem - apice, "quadros": quadros,
			"velocidade_inicial": velocidade_inicial, "descida_normal": descida_normal}


func _verificar_teto(cena: PackedScene) -> void:
	var jogador := await _montar(cena)
	_adicionar_plataforma(jogador.get_parent(), Vector2(600.0, 390.0))
	await process_frame
	Input.action_press(&"pular")
	await process_frame
	Input.action_release(&"pular")
	for _quadro in 24:
		if jogador.is_on_ceiling():
			break
		await process_frame
	_conferir(jogador.is_on_ceiling() and jogador.velocity.y >= 0.0,
			cena.resource_path.get_file() + " interrompe a subida ao colidir com o teto")
	await process_frame
	_conferir(is_equal_approx(jogador.velocity.y, jogador.get_gravity().y / PHYSICS_FPS),
			"após bater no teto, desce com a gravidade normal")
	jogador.get_parent().queue_free()
	await process_frame


func _montar(cena: PackedScene) -> CharacterBody2D:
	var arena := Node2D.new()
	root.add_child(arena)
	_adicionar_plataforma(arena, Vector2(600.0, 520.0))
	var jogador := cena.instantiate() as CharacterBody2D
	jogador.position = Vector2(600.0, 470.0)
	arena.add_child(jogador)
	var sprite := jogador.get_node("AnimatedSprite2D") as AnimatedSprite2D
	for _quadro in 100:
		if jogador.is_on_floor() and sprite.animation != &"Aparecendo":
			break
		await process_frame
	return jogador


func _adicionar_plataforma(arena: Node, posicao: Vector2) -> void:
	var corpo := StaticBody2D.new()
	var colisao := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = Vector2(1200.0, 40.0)
	colisao.shape = retangulo
	corpo.position = posicao
	corpo.add_child(colisao)
	arena.add_child(corpo)


func _conferir(condicao: bool, descricao: String) -> void:
	_verificacoes += 1
	if not condicao:
		_falhas += 1
		printerr("FALHA: ", descricao)
