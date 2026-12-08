extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/jump_buffer_test.gd.

const JumpBuffer := preload("res://Scripts/jump_buffer.gd")
const PLAYER_SCENES := [
	preload("res://Scenes/Personagens/player.tscn"),
	preload("res://Scenes/Personagens/player_kunai.tscn"),
]
const CAR_SCENE := preload("res://Scenes/Carros/carro_vermelho.tscn")
const FASES := ["Tutorial", "Level_1", "Level_2", "Level_3", "Level_4", "Level_5", "BossFight", "FaseBatalha"]

var _jogador
var _contexto := ""
var _falhas := 0
var _verificacoes := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	_verificar_janela()
	for cena: PackedScene in PLAYER_SCENES:
		await _verificar_controle(cena)
	for fase in FASES:
		await _verificar_fase(fase)
	print("JUMP_BUFFER: %d verificações, %d falhas" % [_verificacoes, _falhas])
	quit(1 if _falhas else 0)


func _verificar_janela() -> void:
	var buffer := JumpBuffer.new()
	var delta := 1.0 / 60.0
	for quadro in 9:
		buffer.should_jump(quadro == 0, false, 0.15, delta)
	_conferir(buffer.should_jump(false, true, 0.15, delta), "aceita pouso no limite de 150 ms")
	_conferir(not buffer.should_jump(false, true, 0.15, delta), "consome o comando uma única vez")
	for quadro in 10:
		buffer.should_jump(quadro == 0 or quadro == 8, false, 0.15, delta)
	_conferir(buffer.should_jump(false, true, 0.15, delta), "novo toque renova a janela")
	for quadro in 10:
		buffer.should_jump(quadro == 0, false, 0.15, delta)
	_conferir(not buffer.should_jump(false, true, 0.15, delta), "descarta pouso após a janela")


func _verificar_controle(cena: PackedScene) -> void:
	_contexto = cena.resource_path.get_file()
	var arena := Node2D.new()
	root.add_child(arena)
	var piso := StaticBody2D.new()
	var colisao := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = Vector2(4000.0, 40.0)
	colisao.shape = retangulo
	piso.position = Vector2(700.0, 520.0)
	piso.add_child(colisao)
	arena.add_child(piso)
	_jogador = cena.instantiate()
	_jogador.position = Vector2(600.0, 490.0)
	arena.add_child(_jogador)

	await _tocar("pular")
	_conferir(_jogador.animated_sprite.animation == &"Aparecendo"
			and not _jogador._jump_buffer.has_pending(), "aparecimento ignora o toque")
	_conferir(await _esperar_pouso(), "inicia no chão após aparecer")
	var altura_do_piso: float = _jogador.position.y
	await _tocar("pular")
	_conferir(_jogador.velocity.y < -400.0 and _jogador.air_jump_available, "salto imediato")
	await _tocar("pular")
	_conferir(_jogador.velocity.y < -400.0 and not _jogador.air_jump_available, "pulo duplo imediato")
	var velocidade_antes_do_toque: float = _jogador.velocity.y
	await _tocar("pular")
	_conferir(_jogador._jump_buffer.has_pending() and _jogador.velocity.y > velocidade_antes_do_toque,
			"terceiro toque aguarda e expira antes de um pouso distante")
	_conferir(await _esperar_pouso(), "pousa após o terceiro toque")
	await _quadros(4)
	_conferir(_jogador.is_on_floor() and not _jogador._jump_buffer.has_pending(), "toque expirado não salta")

	await _preparar_pouso(altura_do_piso - 25.0)
	Input.action_press("pular")
	await _quadros(1)
	_conferir(_jogador._jump_buffer.has_pending() and _jogador.velocity.y > 0.0, "armazena antes do contato")
	paused = true
	var posicao: Vector2 = _jogador.position
	await _quadros(20)
	_conferir(_jogador._jump_buffer.has_pending() and _jogador.position == posicao, "pausa congela a janela")
	paused = false
	await _conferir_salto_apos_pouso("salta ao pousar após continuar")
	_conferir(await _esperar_pouso(), "um toque executa apenas um salto")
	await _quadros(15)
	_conferir(_jogador.is_on_floor(), "manter pular pressionado não repete o salto")
	Input.action_release("pular")
	await _quadros(1)

	for habilitado in [false, true]:
		_jogador.jump_buffer_enabled = habilitado
		_jogador.jump_buffer_duration = 0.0 if habilitado else 0.15
		await _preparar_pouso(altura_do_piso - 25.0)
		await _tocar("pular")
		_conferir(not _jogador._jump_buffer.has_pending() and await _esperar_pouso(),
				"sem janela ativa, o toque antecipado é descartado")
		await _quadros(3)
		_conferir(_jogador.is_on_floor(), "sem janela ativa, não salta ao pousar")
		await _tocar("pular")
		_conferir(_jogador.velocity.y < -400.0, "sem janela ativa, salto imediato funciona")
		await _tocar("pular")
		_conferir(_jogador.velocity.y < -400.0 and not _jogador.air_jump_available,
				"sem janela ativa, pulo duplo imediato funciona")
		_conferir(await _esperar_pouso(), "pousa após o pulo duplo sem janela ativa")
	_jogador.jump_buffer_duration = 0.15

	if "can_move" in _jogador:
		await _preparar_pouso(altura_do_piso - 25.0)
		await _tocar("pular")
		_conferir(_jogador._jump_buffer.has_pending(), "há um toque antes de bloquear o controle")
		_jogador.can_move = false
		_conferir(not _jogador._jump_buffer.has_pending(), "bloquear o controle limpa o toque anterior")
		await _tocar("pular")
		_conferir(not _jogador._jump_buffer.has_pending(), "bloqueio ignora novos toques")
		_jogador.can_move = true
		_conferir(await _esperar_pouso(), "pousa após liberar o tutorial")
		await _quadros(2)
		_conferir(_jogador.is_on_floor(), "liberar o tutorial não reaproveita toques")

	await _verificar_fast_fall(altura_do_piso)
	await _verificar_dash()
	await _verificar_veiculo(arena, altura_do_piso)

	if _jogador.has_method("start_exit_run"):
		await _preparar_pouso(altura_do_piso - 25.0)
		await _tocar("pular")
		_conferir(_jogador._jump_buffer.has_pending(), "há um toque antes da corrida final")
		_jogador.start_exit_run()
		_conferir(not _jogador._jump_buffer.has_pending(), "corrida final limpa o toque anterior")
		await _tocar("pular")
		_conferir(not _jogador._jump_buffer.has_pending() and await _esperar_pouso(),
				"corrida final ignora novos toques")
		_jogador.queue_free()
		await _quadros(1)
		_jogador = cena.instantiate()
		_jogador.position = Vector2(600.0, 490.0)
		arena.add_child(_jogador)
		_conferir(not _jogador._jump_buffer.has_pending() and await _esperar_pouso(),
				"nova instância inicia com o buffer vazio")

	await _preparar_pouso(altura_do_piso - 25.0)
	await _tocar("pular")
	_conferir(_jogador._jump_buffer.has_pending(), "há um toque antes da morte")
	_jogador.take_damage(_jogador.health)
	_conferir(not _jogador._jump_buffer.has_pending() and _jogador.is_queued_for_deletion(),
			"morte limpa o comando")
	arena.queue_free()
	await _quadros(1)


func _verificar_fast_fall(altura_do_piso: float) -> void:
	await _tocar("pular")
	Input.action_press("mover_baixo")
	await _quadros(1)
	_conferir(_jogador.velocity.y > 250.0, "Fast Fall interrompe a subida")
	await _tocar("pular")
	_conferir(_jogador.velocity.y < -400.0 and not _jogador.air_jump_available,
			"pulo duplo interrompe Fast Fall com a tecla mantida")
	Input.action_release("mover_baixo")
	await _quadros(1)
	_jogador.position.y = altura_do_piso - 25.0
	Input.action_press("mover_baixo")
	await _quadros(1)
	_conferir(_jogador.velocity.y > 250.0, "novo toque acelera a segunda queda")
	await _tocar("pular")
	await _conferir_salto_apos_pouso("salta após pousar durante Fast Fall")
	await _quadros(2)
	_conferir(_jogador.velocity.y < -350.0, "tecla mantida preserva a subida do salto armazenado")
	Input.action_release("mover_baixo")
	await _quadros(1)
	Input.action_press("mover_baixo")
	await _quadros(1)
	_conferir(_jogador.velocity.y > 250.0, "novo toque cancela a subida do salto armazenado")
	Input.action_release("mover_baixo")
	_conferir(await _esperar_pouso(), "pousa após testar Fast Fall")


func _verificar_dash() -> void:
	await _tocar("dash")
	await _tocar("pular")
	_conferir(_jogador.dashing and _jogador._jump_buffer.has_pending()
			and _jogador.velocity.y == 0.0, "dash guarda o toque sem interromper o movimento")
	await _quadros(11)
	_conferir(not _jogador._jump_buffer.has_pending(), "a janela avança durante o dash")
	var sprite: AnimatedSprite2D = _jogador.animated_sprite
	var ultimo_quadro := sprite.sprite_frames.get_frame_count(&"Dash") - 1
	for quadro in 60:
		if not _jogador.dashing or sprite.frame == ultimo_quadro:
			break
		await _quadros(1)
	_conferir(_jogador.dashing, "alcança o último quadro do dash")
	await _tocar("pular")
	for quadro in 12:
		if not _jogador.dashing and _jogador.velocity.y < 0.0:
			break
		await _quadros(1)
	_conferir(not _jogador.dashing and _jogador.velocity.y < 0.0
			and not _jogador._jump_buffer.has_pending(), "toque recente salta ao fim do dash")
	_conferir(await _esperar_pouso(), "pousa após o salto do dash")


func _verificar_veiculo(arena: Node2D, altura_do_piso: float) -> void:
	var carro := CAR_SCENE.instantiate()
	carro.position = Vector2(800.0, altura_do_piso)
	arena.add_child(carro)
	await _quadros(2)
	carro.tem_esteira = true
	_jogador.position.x = carro.position.x + 15.0
	await _preparar_pouso(carro.position.y - 28.0)
	await _tocar("pular")
	_conferir(await _esperar_pouso(10) and _jogador._is_on_car(),
			"registra o pouso no teto de um veículo em movimento")
	await _quadros(1)
	_conferir(_jogador.velocity.y < -400.0 and not _jogador._jump_buffer.has_pending()
			and _jogador.health == _jogador.MAX_HEALTH, "salta do veículo com o comando armazenado")
	carro.queue_free()


func _verificar_fase(nome: String) -> void:
	_contexto = nome
	change_scene_to_file("res://Scenes/Fases/%s.tscn" % nome)
	await scene_changed
	_jogador = current_scene.get_node("Player")
	_conferir(_jogador.jump_buffer_enabled and is_equal_approx(_jogador.jump_buffer_duration, 0.15),
			"carrega a janela padrão")
	if nome in ["Level_2", "Level_4"]:
		current_scene.gerenciador_carros.stop_spawning()
		current_scene.ate_obstaculo = 1000.0
		current_scene.ate_coleta = 1000.0
	_jogador.position.x = 570.0
	_conferir(await _esperar_pouso(100), "alcança o piso da fase")
	if nome in ["Tutorial", "Level_1"]:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_D
		tecla.pressed = true
		Input.parse_input_event(tecla)
		Input.flush_buffered_events()
		await _quadros(2)
		tecla.pressed = false
		Input.parse_input_event(tecla)
		Input.flush_buffered_events()
		_conferir(_jogador.can_move, "a primeira instrução libera o movimento")
	_jogador.position.x = 570.0
	await _preparar_pouso(_jogador.position.y - 25.0)
	await _tocar("pular")
	await _conferir_salto_apos_pouso("executa o salto armazenado na fase")


func _preparar_pouso(altura: float) -> void:
	# Atualiza primeiro o contato do corpo após tirá-lo do piso.
	_jogador.position.y = altura - 60.0
	_jogador.velocity.y = 0.0
	await _quadros(1)
	_jogador.position.y = altura
	_jogador.velocity.y = 300.0
	_jogador.air_jump_available = false


func _conferir_salto_apos_pouso(descricao: String) -> void:
	var pousou := await _esperar_pouso(10)
	await _quadros(1)
	_conferir(pousou and not _jogador.is_on_floor() and _jogador.velocity.y < -400.0
			and not _jogador._jump_buffer.has_pending(), descricao)


func _esperar_pouso(limite: int = 100) -> bool:
	for quadro in limite:
		if _jogador.is_on_floor() and _jogador.animated_sprite.animation != &"Aparecendo":
			return true
		await _quadros(1)
	return false


func _tocar(acao: StringName) -> void:
	Input.action_press(acao)
	await _quadros(1)
	Input.action_release(acao)
	await _quadros(1)


func _quadros(total: int) -> void:
	for quadro in total:
		await process_frame


func _conferir(condicao: bool, descricao: String) -> void:
	_verificacoes += 1
	if not condicao:
		_falhas += 1
		printerr("FALHA: ", _contexto, " | ", descricao)
