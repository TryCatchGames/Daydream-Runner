extends SceneTree
## Executar com --headless --fixed-fps 60. Simula o percurso em tempo de jogo.

const LEVEL := preload("res://Scenes/Fases/Level_4.tscn")
var falhas := 0

func _initialize() -> void:
	testar.call_deferred()

func conferir(ok: bool, mensagem: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA: ", mensagem)

func testar() -> void:
	change_scene_to_file("res://Scenes/Fases/BossFight.tscn")
	await scene_changed
	current_scene.get_node("Boss1").take_damage(9999)
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == LEVEL.resource_path:
			break
	conferir(current_scene != null and current_scene.scene_file_path == LEVEL.resource_path, "chefe da escola → mapa → fase 4")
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
	ninja.take_damage(99)
	conferir(primeira.encerrada and primeira.get_node("Interface/Reiniciar").visible, "derrota")
	primeira.get_node("Interface/Reiniciar").pressed.emit()
	await scene_changed
	var fase = current_scene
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
	for camada in ["Horizonte", "Quadras", "Estrada"]:
		var faixa = fase.esteira.get_node(camada)
		conferir(faixa.runtime_renderer != null and faixa.get_layout_warnings().is_empty(), camada)
	while is_instance_valid(fase) and not fase.encerrada and frame < 19100:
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
				conferir(fase.esteira.get_scroll_speed() == 520 and jogador.tem_esteira, "retomada")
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
		for item in fase.coletas.get_children():
			tipos[item.kind] = true
		estava_parado = fase.em_batalha
		vida_anterior = jogador.health
	conferir(viu_tiro, "disparo da shuriken")
	conferir(pousou_no_carro, "pouso no teto")
	conferir(pista_com_dano == 0, "travessia dos obstáculos, danos: %d" % pista_com_dano)
	conferir(paradas == 3 and limites == [3, 5, 7], "lotação: %s" % str(limites))
	conferir(cenas.size() == 2 and tipos.size() == 3 and score.get_score() > 0, "variedade, reposição e pontuação")
	conferir(absi(frame - 18900) < 12 and fase.indice == 3, "duração total: %d frames" % frame)
	if fase.indice == 3 and is_instance_valid(jogador) and fase.encerrada:
		await scene_changed
		conferir(current_scene is PhaseTransition and current_scene.next_phase == 5, "mapa 4–5")
		await scene_changed
		conferir(current_scene.scene_file_path.ends_with("/menu_principal.tscn"), "destino provisório")
	print("LEVEL_4: ", falhas, " falhas")
	quit(1 if falhas else 0)
