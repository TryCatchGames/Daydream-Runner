extends SceneTree

const LEVEL_1_PATH := "res://Scenes/Fases/Level_1.tscn"
const LEVEL_2_PATH := "res://Scenes/Fases/Level_2.tscn"
const LEVEL_3_PATH := "res://Scenes/Fases/Level_3.tscn"
const LEVEL_4_PATH := "res://Scenes/Fases/Level_4.tscn"
const LEVEL_5_PATH := "res://Scenes/Fases/Level_5.tscn"
const TRANSITION_PATH := "res://Scenes/Transicoes/transicao_fase.tscn"
const TRANSITION_SCRIPT := preload("res://Scripts/transicao_fase.gd")
const TRANSITION_META: StringName = &"phase_transition_data"

class MemoryProgressStore extends Node:
	var highest_unlocked_stage := 1
	var completed_stages: Array[int] = []
	var stage_scores: Dictionary = {}
	var shuriken_unlocked := false

	func complete_stage(stage: int, score: int) -> void:
		if not completed_stages.has(stage):
			completed_stages.append(stage)
		highest_unlocked_stage = maxi(highest_unlocked_stage, mini(stage + 1, 5))
		stage_scores[stage] = score
		if stage >= 3:
			shuriken_unlocked = true

	func is_stage_unlocked(stage: int) -> bool:
		return stage <= highest_unlocked_stage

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
	var save_original := root.get_node_or_null("SaveManager")
	if save_original != null:
		root.remove_child(save_original)
		save_original.name = "SaveManagerOriginal"
		root.add_child(save_original)
	var save_memoria := MemoryProgressStore.new()
	save_memoria.name = "SaveManager"
	root.add_child(save_memoria)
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
	conferir(save_memoria.stage_scores.get(1, 0) == 200, "a fase 1 persiste o Perfect Run")
	conferir(await _aguardar_resultados(fase1), "a fase 1 abre resultados")
	fase1.call("_continuar")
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
		for _quadro in 75:
			await process_frame
		var save_manager := root.get_node("SaveManager")
		conferir(bool(save_manager.call("is_stage_unlocked", 3)), "concluir a Fase 2 libera a Fase 3")
		conferir((save_manager.get("completed_stages") as Array).has(2), "a conclusão da Fase 2 é persistida")
		fase2.call("_continuar")
		var dados2: Dictionary = get_meta(TRANSITION_META, {})
		conferir(int(dados2.get("current_phase", 0)) == 2 and int(dados2.get("next_phase", 0)) == 3, "a transição registra Fase 2 → Fase 3")
		conferir(str(dados2.get("destination_scene_path", "")) == LEVEL_3_PATH, "a transição da Fase 2 aponta para Level_3")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase2Para3") != null, "o mapa contém a rota Fase 2 → Fase 3")
		conferir(await _aguardar_cena(LEVEL_3_PATH, 300), "a transição da Fase 2 carrega Level_3")

	if current_scene != null and current_scene.scene_file_path == LEVEL_3_PATH:
		var fase3 = current_scene
		conferir(str(fase3.get("next_stage_path")) == LEVEL_4_PATH, "a vitória da Fase 3 aponta para Level_4")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase3Para4") != null, "o mapa contém a rota Fase 3 → Fase 4")
		TRANSITION_SCRIPT.begin(self, 3, 4, LEVEL_4_PATH)
		conferir(await _aguardar_cena(LEVEL_4_PATH, 300), "a transição da Fase 3 carrega Level_4")

	if current_scene != null and current_scene.scene_file_path == LEVEL_4_PATH:
		var fase4 := current_scene
		fase4.call("_concluir")
		fase4.get_node("Player").emit_signal("left_screen_after_finish")
		conferir(await _aguardar_resultados(fase4), "a fase 4 abre resultados")
		fase4.call("_continuar")
		var dados4: Dictionary = get_meta(TRANSITION_META, {})
		conferir(str(dados4.get("destination_scene_path", "")) == LEVEL_5_PATH, "a fase 4 segue para a janela de casa")
		conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase4Para5") != null, "o mapa contém a rota Fase 4 → Fase 5")
		conferir(await _aguardar_cena(LEVEL_5_PATH, 300), "a transição da fase 4 carrega Level_5")
		if current_scene != null and current_scene.scene_file_path == LEVEL_5_PATH:
			var fase5 := current_scene
			var chefe = fase5.get_node("ChefeFinal")
			chefe.take_damage(chefe.health)
			conferir(save_memoria.stage_scores.get(5, 0) == 250, "a vitória final persiste o Perfect Run")
			if await _aguardar_resultados(fase5):
				fase5.get_node("Results/%Continue").pressed.emit()
				conferir(await _aguardar_cena("res://Scenes/Menus/menu_principal.tscn", 80), "a conclusão da fase 5 volta ao menu")
			else:
				conferir(false, "a fase 5 abre resultados")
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
