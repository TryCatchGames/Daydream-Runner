extends SceneTree
## Executar com --headless --fixed-fps 60. Simula o percurso em tempo de jogo.

const LEVEL_PATH := "res://Scenes/Fases/Level_4.tscn"
const CAR_SPAWN_MANAGER := preload("res://Scripts/car_spawn_manager.gd")
var falhas := 0

func _initialize() -> void:
	testar.call_deferred()

func conferir(ok: bool, mensagem: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA: ", mensagem)

func testar() -> void:
	change_scene_to_file("res://Scenes/Fases/Level_3.tscn")
	await scene_changed
	current_scene.get_node("Boss1").take_damage(9999)
	for _frame in 250:
		var coleta := current_scene.get_node_or_null("ShurikenPickup") as Area2D
		if coleta != null:
			var jogador_da_fase_3 := current_scene.get_node("Player") as CharacterBody2D
			jogador_da_fase_3.global_position = coleta.global_position
			break
		await process_frame
	for _frame in 250:
		if current_scene.has_node("Results"):
			break
		await process_frame
	if current_scene.has_node("Results"):
		current_scene.get_node("Results/%Continue").pressed.emit()
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == LEVEL_PATH:
			break
	conferir(current_scene != null and current_scene.scene_file_path == LEVEL_PATH, "chefe da escola → resultados → mapa → fase 4")
	if falhas:
		quit(1)
		return
	var primeira = current_scene
	var ninja = primeira.player
	var poderes = ninja.get_node("PowerUps")
	for i in 70:
		await process_frame
	ninja.take_damage(2)
	conferir(ninja.health == 4, "dano no início da corrida")
	for cena in primeira.trecho.coletas:
		var item = cena.instantiate()
		item.position = ninja.position + Vector2(0, -43)
		primeira.coletas.add_child(item)
		for i in 4:
			await process_frame
		conferir(not is_instance_valid(item), "coleta por colisão")
	conferir(ninja.health == 6 and poderes.is_invincible() and poderes.double_points_remaining > 0, "três efeitos")
	ninja.take_damage(1)
	conferir(ninja.health == 6, "proteção contra dano")
	poderes.clear_effects()
	await create_timer(ninja.damage_invulnerability_duration).timeout
	ninja.take_damage(99)
	conferir(primeira.encerrada and primeira.get_node("Interface/Reiniciar").visible, "derrota")
	conferir(primeira.get_node_or_null("Results") == null, "derrota não abre o ranking")
	primeira.get_node("Interface/Reiniciar").pressed.emit()
	await scene_changed
	var fase = current_scene
	fase.rng.seed = 1
	var gerenciador_carros := fase.get_node("CarSpawnManager") as CAR_SPAWN_MANAGER
	gerenciador_carros.rng.seed = 1
	var jogador = fase.player
	var efeitos = jogador.get_node("PowerUps")
	var score = fase.get_node("HUD/ScoreSystem")
	var cenas := {}
	var tipos := {}
	var limites := [0, 0, 0]
	var paradas := 0
	var estava_parado := false
	var pousou_no_carro := false
	var viu_tiro := false
	var ultimo := 0
	var pista_com_dano := 0
	var vida_anterior: int = jogador.health
	var frame := 0
	var pista_sem_ataque := true
	var salto_final := false
	var tempo_previsto: float = fase.percurso.ultima_parada / fase.esteira.CAR_SPEED + fase.rua_de_casa.corrida
	for i in fase.percurso.ciclos:
		tempo_previsto += fase.trechos[mini(i, 2)].batalha
	var destino: String = fase.proxima_fase
	if destino.is_empty() or not ResourceLoader.exists(destino):
		destino = fase.MENU
	var cena_destino := (load(destino) as PackedScene).resource_path
	for camada in ["Horizonte", "Quadras", "Estrada"]:
		var faixa = fase.esteira.get_node(camada)
		conferir(faixa.runtime_renderer != null, camada)
	while is_instance_valid(fase) and not fase.encerrada and frame < ceili(tempo_previsto * 60) + 200:
		await process_frame
		if not is_instance_valid(jogador) or fase.encerrada:
			break
		Input.action_release("pular")
		frame += 1
		if frame == 90:
			jogador.attack()
			conferir(jogador.animated_sprite.animation == "Attack1Sword", "katana")
			jogador.attack_held = false
		if frame == 150:
			jogador.executar_disparo()
		if frame in range(151, 172):
			for filho in fase.get_children():
				if filho.scene_file_path.ends_with("/shuriken.tscn"):
					viu_tiro = true
		if frame == 55:
			jogador.start_dash()
			conferir(jogador.dashing, "dash")
		if fase.em_batalha:
			if not estava_parado:
				paradas += 1
				conferir(fase.esteira.get_scroll_speed() == 0 and not jogador.tem_esteira, "parada")
				conferir(absf(fase.esquina_atual.global_position.x - 800) < 1, "cruzamento")
			limites[fase.indice] = maxi(limites[fase.indice], fase.inimigos.get_child_count())
			# Mantém o piloto vivo para medir a lotação e força baixas para testar reposição.
			jogador.health = 100
			if fase.inimigos.get_child_count() == fase.trecho.limite and frame % 90 == 0:
				var alvo = fase.inimigos.get_child(0)
				var antes: int = score.get_score()
				efeitos.activate_double_points(1.0)
				alvo.take_damage(99)
				alvo.take_damage(99)
				if alvo.health == 0 and antes != score.get_score():
					conferir(score.get_score() - antes == 200, "ganho único com Double Points")
			for alvo in fase.inimigos.get_children():
				cenas[alvo.scene_file_path] = true
		else:
			if estava_parado:
				conferir(is_equal_approx(fase.esteira.get_scroll_speed(), fase.esteira.CAR_SPEED)
						and jogador.tem_esteira, "retomada")
				jogador.health = 6
				pista_sem_ataque = false
			if fase.inimigos.get_child_count() == 0 and fase.restante < fase.duracao_corrida - 6:
				pista_sem_ataque = true
			if pista_sem_ataque and not estava_parado and jogador.health < vida_anterior:
				pista_com_dano += 1
			for item in fase.trafego.get_children():
				var distancia: float = item.position.x - jogador.position.x
				var antecipacao := 515 if item is AnimatableBody2D else 255
				# No primeiro carro, antecipa o segundo salto para descer sobre o teto.
				# Nos seguintes, salta mais tarde para atravessá-los por cima.
				var segundo_salto := 415 if fase.indice == 0 and fase.obstaculo == 1 else 280
				if distancia < antecipacao and distancia > antecipacao - 45 and ultimo != item.get_instance_id():
					Input.action_press("pular")
					ultimo = item.get_instance_id()
				elif ultimo == item.get_instance_id() and item is AnimatableBody2D and distancia < segundo_salto and distancia > segundo_salto - 17:
					Input.action_press("pular")
			pousou_no_carro = pousou_no_carro or jogador._is_on_car()
			if fase.indice == 3 and fase.restante < 0.15 and jogador.is_on_floor() and not salto_final:
				Input.action_press("pular")
				salto_final = true
		for item in fase.coletas.get_children():
			tipos[item.kind] = true
		estava_parado = fase.em_batalha
		vida_anterior = jogador.health
	conferir(viu_tiro, "disparo da shuriken")
	conferir(pousou_no_carro, "pouso no teto")
	conferir(pista_com_dano == 0, "travessia dos obstáculos, danos: %d" % pista_com_dano)
	var limites_configurados: Array[int] = [
		fase.saida_da_escola.limite, fase.avenida_comercial.limite, fase.bairro_residencial.limite
	]
	conferir(paradas == 3 and limites == limites_configurados, "lotação: %s" % str(limites))
	conferir(
		cenas.size() == 5
		and cenas.has("res://Scenes/Personagens/inimigo_Esqueleto.tscn")
		and cenas.has("res://Scenes/Personagens/inimigo_chupacu.tscn")
		and cenas.has("res://Scenes/Personagens/inimigo_demonio_machado.tscn")
		and tipos.size() == 3
		and score.get_score() > 0,
		"variedade de inimigos, reposição e pontuação"
	)
	conferir(absi(frame - roundi(tempo_previsto * 60)) < 12 and fase.indice == 3,
		"duração total: %d frames, trecho %d, jogador vivo: %s" % [
			frame, fase.indice, is_instance_valid(jogador)
		])
	if fase.indice == 3 and is_instance_valid(jogador) and fase.encerrada:
		var pontuacao_final: int = score.get_score()
		conferir(fase.get_node_or_null("Results") == null, "ranking aguarda a corrida final")
		conferir(score.award(&"enemy_defeated", 100) == 0 and score.get_score() == pontuacao_final, "score congelado")
		conferir(salto_final and not jogador.is_on_floor() and jogador.animated_sprite.animation in [&"Jump", &"Fall"], "conclusão no ar preserva animação de salto ou queda")
		Input.action_release("pular")
		var inicio_saida: float = jogador.position.x
		var vida_na_saida: int = jogador.health
		var velocidade_inicial: float = fase.esteira.get_scroll_speed()
		var sinais_saida: Array[int] = []
		jogador.left_screen_after_finish.connect(func() -> void: sinais_saida.append(1))
		Input.action_press("mover_frente")
		Input.action_press("attack")
		jogador.take_damage(99)
		for i in 70:
			await process_frame
		Input.action_release("mover_frente")
		Input.action_release("attack")
		conferir(jogador.health == vida_na_saida and jogador.position.x > inicio_saida
				and jogador.animated_sprite.animation == &"Running" and not jogador.animated_sprite.flip_h,
				"corrida final ignora comandos e dano")
		conferir(velocidade_inicial > 0 and is_zero_approx(fase.esteira.get_scroll_speed()), "esteira desacelera até parar")
		for i in 300:
			if not sinais_saida.is_empty():
				break
			await process_frame
		var sprite: AnimatedSprite2D = jogador.animated_sprite
		var quadro := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		var limites_sprite := sprite.get_global_transform_with_canvas() * Rect2(sprite.offset, quadro.get_size())
		conferir(sinais_saida.size() == 1 and jogador.position.x > 1190
				and limites_sprite.position.x >= jogador.get_viewport_rect().end.x
				and current_scene == fase, "saída completa do sprite antes da transição")
		var resultados: CanvasLayer = fase.get_node("Results")
		var vitoria: ScoreSystem.Victory = resultados._run.victory
		conferir(vitoria.final_score == pontuacao_final and resultados._run.score == pontuacao_final
				and resultados.get_node("%ScoreReveal/ScoreLine/FinalScore").text == "%05d" % vitoria.base_score,
				"placar após a saída")
		var classificacao: Array = resultados._run.entries.duplicate(true)
		resultados.get_node("%Replay").pressed.emit()
		await scene_changed
		fase = current_scene
		conferir(fase.scene_file_path == LEVEL_PATH and not fase.encerrada
			and fase.indice == 0 and fase.ciclos_concluidos == 0 and fase.player.health == 6
			and fase.get_node("HUD/ScoreSystem").get_score() == 0, "reinício da fase pelo placar")
		fase._concluir()
		await fase.player.left_screen_after_finish
		resultados = fase.get_node("Results")
		conferir(resultados._run.entries == classificacao, "reinício sem confirmação mantém recordes")
		resultados.get_node("%Continue").pressed.emit()
		await scene_changed
		conferir(current_scene is PhaseTransition and current_scene.next_phase == 5, "mapa 4–5")
		await scene_changed
		conferir(current_scene.scene_file_path == cena_destino, "destino configurado após o mapa")
	print("LEVEL_4: ", falhas, " falhas")
	quit(1 if falhas else 0)
