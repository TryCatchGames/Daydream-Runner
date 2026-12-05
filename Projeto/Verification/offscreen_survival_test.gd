extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/offscreen_survival_test.gd.
## Para capturar a janela, execute com renderização e acrescente -- --capturar.

const LEVEL := preload("res://Scenes/Fases/Level_4.tscn")
const POSTE := preload("res://Scenes/Outros/poste_caido.tscn")
const Level := preload("res://Scripts/level_4.gd")
const Player := preload("res://Scripts/player.gd")
const Indicador := preload("res://Scripts/offscreen_indicator.gd")

var _falhas := 0
var _verificacoes := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	change_scene_to_packed(LEVEL)
	await scene_changed
	var fase := current_scene as Level
	var jogador := fase.player as Player
	var indicador := fase.sobrevivencia.indicador
	var barra: ColorRect = indicador.get_node("Trilho/Barra")
	var trilho: ColorRect = indicador.get_node("Trilho")
	var cabeca: TextureRect = indicador.get_node("Cabeca")
	fase.ate_obstaculo = 1000.0
	fase.gerenciador_carros.stop_spawning()
	await _esperar_aparecer(jogador)
	jogador.position.x = 10.0
	await _quadros(1)
	_conferir(jogador.position.x < 50.0 and not indicador.visible, "origem fora e silhueta ainda na janela")
	await _sair_pela_esquerda(indicador)
	_conferir(is_instance_valid(jogador) and jogador.health == 6 and indicador.visible,
			"jogador vivo após a saída completa durante a corrida")
	_conferir(is_equal_approx(fase.sobrevivencia.tempo_restante, 5.0) and barra.size.x == trilho.size.x
			and barra.color == indicador.barra_verde, "cinco segundos e barra verde cheia na saída")
	_conferir(cabeca.texture.resource_path == "res://Sprites/HUD/ninjinha_head.png"
			and cabeca.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and indicador.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "asset e filtro do marcador")

	var altura_inicial := indicador.position.y
	Input.action_press("pular")
	await _quadros(4)
	Input.action_release("pular")
	_conferir(jogador.velocity.y < 0.0 and indicador.position.y < altura_inicial, "salto rastreado fora da janela")
	await _quadros(12)
	Input.action_press("pular")
	await _quadros(2)
	Input.action_release("pular")
	_conferir(not jogador.air_jump_available and jogador.velocity.y < -300.0, "pulo duplo preservado")
	await _quadros(9)
	if "--capturar" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var imagem := root.get_texture().get_image()
		_conferir(imagem.save_png("user://sobrevivencia-fase-4.png") == OK, "captura da Level_4")
		print(ProjectSettings.globalize_path("user://sobrevivencia-fase-4.png"))
	var altura_no_ar := indicador.position.y
	for i in 90:
		if jogador.is_on_floor():
			break
		await process_frame
	_conferir(jogador.is_on_floor() and indicador.position.y > altura_no_ar, "queda rastreada e chão fora da tela")
	_conferir(indicador.visible and barra.size.x < trilho.size.x and barra.size.x > 0.0, "barra em regressão")
	var altura_no_chao := jogador.position.y
	jogador.set_physics_process(false)
	jogador.position.y = -200.0
	await _quadros(1)
	var topo_vidro: float = indicador.position.y
	jogador.position.y = 900.0
	await _quadros(1)
	_conferir(jogador.position.y == 900.0 and indicador.position.y > topo_vidro
			and indicador.get_global_rect().end.y < 680.0, "limites visuais preservam as coordenadas do jogador")
	jogador.position.y = altura_no_chao
	jogador.set_physics_process(true)
	var tempo := fase.sobrevivencia.tempo_restante
	var largura := barra.size.x
	paused = true
	await _quadros(45)
	_conferir(fase.sobrevivencia.tempo_restante == tempo and barra.size.x == largura, "pausa congela relógio e barra")
	paused = false
	var x_recuado := jogador.position.x
	Input.action_press("mover_tras")
	for i in 60:
		if not indicador.visible:
			break
		await process_frame
	Input.action_release("mover_tras")
	_conferir(not indicador.visible and jogador.position.x > x_recuado and fase.sobrevivencia.tempo_restante == 5.0,
			"retorno com a corrida normal cancela a contagem")

	await _sair_pela_esquerda(indicador)
	_conferir(indicador.visible and barra.size.x == trilho.size.x and fase.sobrevivencia.tempo_restante == 5.0,
			"nova saída reinicia o prazo e a barra")
	await _quadros(10)
	Input.action_press("mover_tras")
	await _quadros(2)
	Input.action_press("dash")
	await _quadros(3)
	Input.action_release("dash")
	_conferir(jogador.dashing and jogador.velocity.x == Player.DASH_SPEED_RIGHT, "dash para a direita fora da tela")
	await _quadros(18)
	Input.action_release("mover_tras")
	_conferir(not indicador.visible, "retorno com dash")

	reload_current_scene()
	await scene_changed
	fase = current_scene as Level
	jogador = fase.player
	indicador = fase.sobrevivencia.indicador
	barra = indicador.get_node("Trilho/Barra")
	trilho = indicador.get_node("Trilho")
	fase._ao_chegar_na_esquina(fase.percurso.paradas[0], true)
	fase.ate_inimigo = 1000.0
	await _esperar_aparecer(jogador)
	await _sair_pela_esquerda(indicador)
	_conferir(fase.em_batalha and fase.esteira.get_scroll_speed() == 0.0 and indicador.visible,
			"saída disponível durante combate com a esteira parada")
	var poste := POSTE.instantiate() as Area2D
	poste.position = jogador.collision.global_position
	poste.body_entered.connect(fase._tocar_obstaculo.bind(poste))
	fase.trafego.add_child(poste)
	await _quadros(4)
	_conferir(jogador.health == 5 and indicador.visible, "colisão real causa dano convencional fora da tela")

	var poderes := jogador.get_node("PowerUps") as PlayerPowerUps
	poderes.restore_heart()
	poderes.restore_heart()
	poderes.activate_invincibility(10.0)
	var mortes: Array[int] = []
	jogador.died.connect(func() -> void: mortes.append(1))
	await _quadros(145)
	_conferir(indicador.visible and barra.color == indicador.barra_amarela, "barra amarela durante o combate")
	await _quadros(113)
	var contorno: Polygon2D = indicador.get_node("Contorno")
	_conferir(indicador.visible and barra.color == indicador.barra_vermelha
			and contorno.modulate.a < 1.0, "barra vermelha e pulsação no último segundo")
	_conferir(is_equal_approx(barra.size.x / trilho.size.x, fase.sobrevivencia.tempo_restante / 5.0),
			"barra acompanha o relógio da mecânica")
	var quadros_restantes := roundi(fase.sobrevivencia.tempo_restante * 60.0)
	await _quadros(quadros_restantes - 1)
	_conferir(mortes.is_empty() and jogador.health > Player.MAX_HEALTH and poderes.is_invincible(),
			"jogador vivo e invencível imediatamente antes do prazo")
	await _quadros(2)
	_conferir(mortes.size() == 1 and fase.encerrada and not indicador.visible
			and fase.get_node("Interface/Reiniciar").visible and fase.get_node_or_null("Results") == null,
			"prazo causa uma derrota, inclusive com vida extra e invencibilidade")

	fase.get_node("Interface/Reiniciar").pressed.emit()
	await scene_changed
	fase = current_scene as Level
	jogador = fase.player
	indicador = fase.sobrevivencia.indicador
	_conferir(not indicador.visible and fase.sobrevivencia.tempo_restante == 5.0 and jogador.health == 6,
			"reinício recria o estado da sobrevivência")
	await _esperar_aparecer(jogador)
	jogador.position.x = 10.0
	await _sair_pela_esquerda(indicador)
	jogador.take_damage(99)
	_conferir(fase.encerrada and not indicador.visible and not fase.sobrevivencia.is_physics_processing(),
			"dano fatal convencional cancela a contagem imediatamente")
	fase.get_node("Interface/Reiniciar").pressed.emit()
	await scene_changed
	fase = current_scene as Level
	jogador = fase.player
	indicador = fase.sobrevivencia.indicador
	await _esperar_aparecer(jogador)
	jogador.position.x = 1150.0
	Input.action_press("mover_tras")
	await _quadros(20)
	Input.action_release("mover_tras")
	_conferir(is_equal_approx(jogador.position.x, 1190.0) and not indicador.visible, "limite direito normal")

	# Dispara a chegada pela condição usada no percurso, com o relógio fora da tela ativo.
	jogador.position.x = 10.0
	await _sair_pela_esquerda(indicador)
	_conferir(indicador.visible, "contagem ativa antes de concluir")
	fase.score.award(&"enemy_defeated", 100)
	fase.casa.position.x = fase.percurso.linha_de_parada
	await _quadros(1)
	_conferir(fase.encerrada and not indicador.visible and not fase.sobrevivencia.is_physics_processing()
			and fase.get_node_or_null("Results") == null, "chegada desativa a contagem antes da corrida final")
	for i in 420:
		if fase.get_node_or_null("Results") != null:
			break
		await process_frame
	var resultados := fase.get_node_or_null("Results")
	_conferir(jogador.position.x > 1280.0 and jogador.health == 6 and resultados != null
			and resultados._run.score == 200
			and resultados.get_node("%ScoreReveal/ScoreLine/FinalScore").text == "00100",
			"saída pela direita e leaderboard com Perfect Run")

	fase.queue_free()
	await _quadros(2)
	print("SOBREVIVÊNCIA: %d verificações, %d falhas" % [_verificacoes, _falhas])
	quit(1 if _falhas else 0)


func _esperar_aparecer(jogador: Player) -> void:
	for i in 120:
		if jogador.animated_sprite.animation != &"Aparecendo":
			break
		await process_frame


func _sair_pela_esquerda(indicador: Indicador) -> void:
	Input.action_press("mover_frente")
	for i in 90:
		if indicador.visible:
			break
		await process_frame
	Input.action_release("mover_frente")


func _quadros(total: int) -> void:
	for i in total:
		await process_frame


func _conferir(ok: bool, descricao: String) -> void:
	_verificacoes += 1
	if not ok:
		_falhas += 1
		printerr("FALHA: ", descricao)
