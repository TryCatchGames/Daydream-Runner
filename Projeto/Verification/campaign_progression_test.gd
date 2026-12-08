extends SceneTree

const LEVEL_1_PATH := "res://Scenes/Fases/Level_1.tscn"
const LEVEL_2_PATH := "res://Scenes/Fases/Level_2.tscn"
const LEVEL_3_PATH := "res://Scenes/Fases/Level_3.tscn"
const LEVEL_4_PATH := "res://Scenes/Fases/Level_4.tscn"
const LEVEL_5_PATH := "res://Scenes/Fases/Level_5.tscn"
const TRANSITION_PATH := "res://Scenes/Transicoes/transicao_fase.tscn"
const TRANSITION_META: StringName = &"phase_transition_data"

var falhas := 0


func _initialize() -> void:
	# Run scene transition tweens faster in headless validation.
	Engine.time_scale = 10.0
	validar.call_deferred()


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)


func _aguardar_cena(caminho: String, quadros: int) -> bool:
	for _quadro in quadros:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == caminho:
			return true
	return current_scene != null and current_scene.scene_file_path == caminho


func validar() -> void:
	var expected_dir := OS.get_environment("DAYDREAM_RANKING_TEST_USER_DIR")
	if expected_dir.is_empty() or expected_dir.replace("\\", "/") != OS.get_user_data_dir():
		printerr("Configure um diretório user:// isolado em DAYDREAM_RANKING_TEST_USER_DIR.")
		quit(2)
		return
	var save_manager := root.get_node("SaveManager")
	save_manager.select_slot(1)
	var transicao := load(TRANSITION_PATH) as PackedScene
	var cena_transicao := transicao.instantiate()
	var fase1 := (load(LEVEL_1_PATH) as PackedScene).instantiate()
	root.add_child(fase1)
	current_scene = fase1
	await process_frame
	fase1.set_physics_process(false)
	fase1.get_node("Esteira").set_physics_process(false)
	fase1.get_node("Esteira/Percurso").set_physics_process(false)
	fase1.get_node("HUD/ScoreSystem").award(&"enemy_defeated", 100)
	fase1.call("_concluir_fase")
	await _confirmar_e_seguir(fase1, 1, 200)
	var dados1: Dictionary = get_meta(TRANSITION_META, {})
	conferir(int(dados1.get("current_phase", 0)) == 1 and int(dados1.get("next_phase", 0)) == 2, "a transição registra Fase 1 → Fase 2")
	conferir(str(dados1.get("destination_scene_path", "")) == LEVEL_2_PATH, "a transição da Fase 1 aponta para Level_2")
	conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase1Para2") != null, "o mapa contém a rota Fase 1 → Fase 2")
	conferir(await _aguardar_cena(LEVEL_2_PATH, 300), "a transição da Fase 1 carrega Level_2")

	if current_scene != null and current_scene.scene_file_path == LEVEL_2_PATH:
		var fase2 = current_scene
		fase2.set_physics_process(false)
		fase2.get_node("Player").set_physics_process(false)
		conferir(str(fase2.get("proxima_fase")) == LEVEL_3_PATH, "Level_2 configura Level_3 como próxima fase")
		fase2.call("_concluir")
		conferir(bool(save_manager.call("is_stage_unlocked", 3)), "concluir a Fase 2 libera a Fase 3")
		conferir((save_manager.get("completed_stages") as Array).has(2), "a conclusão da Fase 2 é persistida")
		await _confirmar_e_seguir(fase2, 2, 0)
		var dados2: Dictionary = get_meta(TRANSITION_META, {})
		conferir(int(dados2.get("current_phase", 0)) == 2 and int(dados2.get("next_phase", 0)) == 3, "a transição registra Fase 2 → Fase 3")
		conferir(str(dados2.get("destination_scene_path", "")) == LEVEL_3_PATH, "a transição da Fase 2 aponta para Level_3")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase2Para3") != null, "o mapa contém a rota Fase 2 → Fase 3")
		conferir(await _aguardar_cena(LEVEL_3_PATH, 300), "a transição da Fase 2 carrega Level_3")

	if current_scene != null and current_scene.scene_file_path == LEVEL_3_PATH:
		var fase3 = current_scene
		conferir(str(fase3.get("next_stage_path")) == LEVEL_4_PATH, "a vitória da Fase 3 aponta para Level_4")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase3Para4") != null, "o mapa contém a rota Fase 3 → Fase 4")
		var chefe: Boss1 = fase3.get_node("Boss1")
		var jogador: CharacterBody2D = fase3.get_node("Player")
		var vida: int = jogador.get("health")
		chefe.take_damage(chefe.health, jogador)
		jogador.call("take_damage", 1)
		conferir(int(jogador.get("health")) == vida, "a sequência de vitória bloqueia dano")
		conferir(not bool(save_manager.get("shuriken_unlocked")), "derrotar o chefe ainda não libera a shuriken")
		for _quadro in 160:
			var coleta := fase3.get_node_or_null("ShurikenPickup") as Area2D
			if coleta != null:
				jogador.global_position = coleta.global_position
				break
			await process_frame
		for _quadro in 30:
			if bool(save_manager.get("shuriken_unlocked")):
				break
			await process_frame
		conferir(bool(save_manager.get("shuriken_unlocked")), "a shuriken é liberada antes de confirmar o recorde")
		await _confirmar_e_seguir(fase3, 3, 1050)
		conferir(await _aguardar_cena(LEVEL_4_PATH, 300), "a transição da Fase 3 carrega Level_4")

	if current_scene != null and current_scene.scene_file_path == LEVEL_4_PATH:
		var fase4 := current_scene
		fase4.call("_concluir")
		fase4.get_node("Player").emit_signal("left_screen_after_finish")
		await _confirmar_e_seguir(fase4, 4, 0)
		var dados4: Dictionary = get_meta(TRANSITION_META, {})
		conferir(str(dados4.get("destination_scene_path", "")) == LEVEL_5_PATH, "a fase 4 segue para a janela de casa")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase4Para5") != null, "o mapa contém a rota Fase 4 → Fase 5")
		conferir(await _aguardar_cena(LEVEL_5_PATH, 300), "a transição da fase 4 carrega Level_5")
		if current_scene != null and current_scene.scene_file_path == LEVEL_5_PATH:
			var fase5 := current_scene
			var chefe: InimigoBossFinal = fase5.get_node("ChefeFinal")
			fase5.get_node("Player").set_physics_process(false)
			chefe.dano_contato = 0
			for _quadro in 160:
				if chefe.state != InimigoBossFinal.State.START:
					break
				await process_frame
			chefe.take_damage(chefe.health)
			for _quadro in 160:
				if chefe.phase == InimigoBossFinal.CombatPhase.FASE_2:
					break
				await process_frame
			chefe.take_damage(chefe.health)
			conferir(save_manager.get_slot_data(1).completed_game, "a vitória final conclui a campanha antes do ranking")
			await _confirmar_e_seguir(fase5, 5, 100)
			conferir(await _aguardar_cena("res://Scenes/Menus/menu_principal.tscn", 80), "a conclusão da fase 5 volta ao menu")
	cena_transicao.free()
	if falhas == 0:
		print("CAMPAIGN_PROGRESSION: aprovado")
	else:
		printerr("CAMPAIGN_PROGRESSION: %d falha(s)" % falhas)
	Engine.time_scale = 1.0
	quit(0 if falhas == 0 else 1)


func _aguardar_resultados(fase: Node) -> bool:
	for quadro in 160:
		if fase.has_node("Results"):
			return true
		await process_frame
	return fase.has_node("Results")


func _confirmar_e_seguir(fase: Node, numero: int, pontos: int) -> void:
	var abriu := await _aguardar_resultados(fase)
	conferir(abriu, "a fase %d abre resultados" % numero)
	if not abriu:
		return
	var resultados := fase.get_node("Results")
	var save_manager := root.get_node("SaveManager")
	conferir(save_manager.get_ranking(numero).is_empty(), "a fase %d mantém o ranking vazio até confirmar" % numero)
	conferir(resultados._run.score == pontos, "pontuação final da fase %d" % numero)
	var entrada: LineEdit = resultados.get_node("%Initials")
	entrada.text = "0%02d" % numero
	entrada.text_changed.emit(entrada.text)
	resultados.get_node("%Save").pressed.emit()
	var registros: Array = save_manager.get_ranking(numero)
	conferir(registros.size() == 1 and registros[0].initials == entrada.text and registros[0].score == pontos,
		"a fase %d grava exatamente um registro com nickname" % numero)
	resultados.get_node("%Continue").pressed.emit()
