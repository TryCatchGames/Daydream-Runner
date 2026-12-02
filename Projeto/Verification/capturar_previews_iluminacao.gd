extends SceneTree

const CENAS := [
	{"nome": "tutorial", "caminho": "res://Scenes/Fases/Tutorial.tscn"},
	{"nome": "level_1", "caminho": "res://Scenes/Fases/Level_1.tscn"},
	{"nome": "level_2", "caminho": "res://Scenes/Fases/Level_2.tscn"},
	{"nome": "fase_3_boss", "caminho": "res://Scenes/Fases/BossFight.tscn"},
	{"nome": "level_4", "caminho": "res://Scenes/Fases/Level_4.tscn"},
	{"nome": "fase_batalha_teste", "caminho": "res://Scenes/Fases/FaseBatalha.tscn"},
]


func _initialize() -> void:
	capturar.call_deferred()


func capturar() -> void:
	var pasta := ProjectSettings.globalize_path("res://.godot/previews_iluminacao")
	DirAccess.make_dir_recursive_absolute(pasta)
	root.size = Vector2i(1280, 720)

	for fase in CENAS:
		var packed := load(fase.caminho) as PackedScene
		if packed == null:
			printerr("Nao foi possivel carregar ", fase.caminho)
			continue

		var cena := packed.instantiate()
		root.add_child(cena)
		current_scene = cena
		await process_frame
		await RenderingServer.frame_post_draw

		var imagem := root.get_texture().get_image()
		var caminho_imagem := pasta.path_join(fase.nome + ".png")
		var erro := imagem.save_png(caminho_imagem)
		if erro != OK:
			printerr("Falha ao salvar preview: ", caminho_imagem, " erro=", erro)
		else:
			print("PREVIEW_ILUMINACAO: ", caminho_imagem)

		current_scene = null
		cena.queue_free()
		await process_frame

	quit()
