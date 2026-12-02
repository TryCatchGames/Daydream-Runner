extends SceneTree

const LEVEL_1_PATH := "res://Scenes/Fases/Level_1.tscn"
const LEVEL_2_PATH := "res://Scenes/Fases/Level_2.tscn"
const LEVEL_3_PATH := "res://Scenes/Fases/Level_3.tscn"
const LEVEL_4_PATH := "res://Scenes/Fases/Level_4.tscn"
const TRANSITION_PATH := "res://Scenes/Transicoes/transicao_fase.tscn"
const TRANSITION_SCRIPT := preload("res://Scripts/transicao_fase.gd")
const TRANSITION_META: StringName = &"phase_transition_data"

class MemoryProgressStore extends Node:
	var highest_unlocked_stage := 1
	var completed_stages: Array[int] = []
	var stage_scores: Dictionary = {}

	func complete_stage(stage: int, score: int) -> void:
		if not completed_stages.has(stage):
			completed_stages.append(stage)
		highest_unlocked_stage = maxi(highest_unlocked_stage, mini(stage + 1, 5))
		stage_scores[stage] = score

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
	conferir(bool(fase1.get("progressao_automatica_ao_fim")), "a fase 1 habilita a progressão ao concluir o tutorial")
	fase1.set("current_state", 3)
	var percurso1: Node = fase1.get_node("Esteira/Percurso")
	percurso1.set("distancia", float(percurso1.get("fim")))
	fase1.call("_physics_process", 0.0)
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

	var fase4 = current_scene if current_scene != null and current_scene.scene_file_path == LEVEL_4_PATH else (load(LEVEL_4_PATH) as PackedScene).instantiate()
	conferir(str(fase4.get("proxima_fase")) == "", "Level_4 não aponta para a cena de teste FaseBatalha")
	conferir(cena_transicao.get_node_or_null("MapOverlay/Routes/Fase4Para5") != null, "o mapa mantém a rota Fase 4 → Fase 5 para uso quando a fase existir")
	if fase4 != current_scene:
		fase4.free()
	cena_transicao.free()
	if falhas == 0:
		print("CAMPAIGN_PROGRESSION: aprovado")
	else:
		printerr("CAMPAIGN_PROGRESSION: %d falha(s)" % falhas)
	Engine.time_scale = 1.0
	quit(0 if falhas == 0 else 1)
