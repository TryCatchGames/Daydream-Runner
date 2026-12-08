extends Node
## Execute com APPDATA isolado. DAYDREAM_MENU_TEST_DIR deve corresponder a user://.
## Execute a cena menu_visual_test.tscn. Para renderizar, passe --fullscreen
## ou use -- --janela. DAYDREAM_MENU_PREVIEWS opcional recebe os PNGs.

const INPUT := preload("res://Scripts/game_input.gd")
const MENUS := "res://Scenes/Menus/"
const PHASES := "res://Scenes/Fases/"
const MAIN := MENUS + "menu_principal.tscn"
const EXTRAS := MENUS + "extras.tscn"
const SAVES := MENUS + "selecionar_save.tscn"
const PICK := MENUS + "selecao_fases.tscn"
const CREDITS := MENUS + "créditos.tscn"
const RANKING := MENUS + "ranking_global.tscn"

var _checks := 0
var _failures := 0
var _output := ""
var _input: INPUT
var _save: Node
var _music: Node
var _menu_track: AudioStreamPlayer
var _pointer := Vector2.ZERO

@onready var _tree := get_tree()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var expected := OS.get_environment("DAYDREAM_MENU_TEST_DIR").replace("\\", "/")
	if expected.is_empty() or expected != OS.get_user_data_dir():
		printerr("Use um perfil user:// isolado novo para os testes de exclusão.")
		_tree.quit(2)
		return
	_save = _tree.root.get_node("SaveManager")
	for slot in range(1, 4):
		if _save.slot_has_data(slot):
			printerr("O perfil de teste precisa começar sem saves.")
			_tree.quit(2)
			return
	_input = _tree.root.get_node("GameInput") as INPUT
	_music = _tree.root.get_node("MusicSettings")
	_menu_track = _tree.root.get_node("MenuMusic").get_child(0) as AudioStreamPlayer
	_output = OS.get_environment("DAYDREAM_MENU_PREVIEWS")
	if "--janela" in OS.get_cmdline_user_args():
		_tree.root.mode = Window.MODE_WINDOWED
		_tree.root.position = Vector2i(0, 0)
		_tree.root.size = Vector2i(1280, 720)
	# Mantenha o verificador na árvore enquanto os menus reais são trocados.
	_tree.current_scene = null
	await _open(MAIN)
	if "--sair" in OS.get_cmdline_user_args():
		await _check_quit()
		return
	if DisplayServer.get_name() != "headless":
		var display_size := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
		print("INÍCIO: modo %d, janela %s, monitor %s." % [_tree.root.mode, _tree.root.size, display_size])
		if "--janela" not in OS.get_cmdline_user_args():
			_check(_tree.root.mode == Window.MODE_FULLSCREEN or _tree.root.mode == Window.MODE_EXCLUSIVE_FULLSCREEN,
				"execução normal inicia em tela cheia")
			_check((display_size - _tree.root.size).abs().length() <= 12, "janela cobre a área do monitor")
	await _check_input()
	await _check_saves()
	await _check_routes()
	await _check_layouts()
	await _check_arcade_button_lifecycle()
	print("MENUS: %d verificações, %d falhas. Janela %s, viewport %s." % [
		_checks, _failures, _tree.root.size, _tree.root.get_visible_rect().size,
	])
	_tree.quit(1 if _failures > 0 else 0)


func _check_arcade_button_lifecycle() -> void:
	var gallery := preload("res://Scenes/Menus/Arcade/gallery_card.tscn")
	var button := gallery.instantiate() as ArcadeButton
	add_child(button)
	_check(button.is_processing(), "card com detalhe válido inicia o balançar")
	remove_child(button)
	_check(not button.is_processing(), "balançar para quando o card sai da árvore")
	add_child(button)
	_check(button.is_processing(), "balançar retoma ao reinserir o mesmo card")

	var detail := button.get_node(button.animated_detail)
	detail.queue_free()
	await _settle()
	_check(not button.is_processing(), "card para ao perder seu detalhe animado")
	button.free()

	var incomplete := gallery.instantiate() as ArcadeButton
	incomplete.animated_detail = NodePath("Art/DetalheAusente")
	add_child(incomplete)
	_check(not incomplete.is_processing(), "caminho de animação ausente não ativa o balançar")
	incomplete.free()


func _check_input() -> void:
	var play := _tree.current_scene.get_node("Jogar") as Button
	var load_game := _tree.current_scene.get_node("CarregarJogo") as Button
	var extras := _tree.current_scene.get_node("Extras") as Button
	var audio := _tree.current_scene.get_node("MusicMute") as Button
	_check(_input.menu_input == INPUT.MenuInput.MOUSE and play.has_focus() and not _marker(play),
		"foco lógico inicial sem destaque")
	await _capture("menu-principal")
	var ornamental_motion := {}
	var ornament := play.get_node("Feedback/Ornament") as Control
	for sample in 12:
		ornamental_motion[ornament.offset_top] = true
		await _tree.create_timer(0.09).timeout
	_check(ornamental_motion.size() > 1, "ornamento oscila sem mover a área do botão")
	_key(KEY_DOWN)
	_check(load_game.has_focus() and _marker(load_game), "seta ativa seleção pelo teclado")
	await _capture("foco-teclado")
	var hit := extras.get_global_rect()
	_move(extras.get_global_rect().get_center())
	await _tree.create_timer(0.17).timeout
	_check(_input.menu_input == INPUT.MenuInput.MOUSE and not _marker(load_game)
		and _edge(extras) > 0.7 and is_zero_approx(_edge(load_game)), "mouse assume o destaque sem duplicar seleção")
	_check(hit == extras.get_global_rect(), "área clicável permanece estável")
	await _capture("hover-mouse")
	var neutral := InputEventJoypadMotion.new()
	neutral.axis = JOY_AXIS_LEFT_Y
	neutral.axis_value = 0.28
	_tree.root.push_input(neutral, true)
	_check(_input.menu_input == INPUT.MenuInput.MOUSE, "ruído analógico não muda a seleção")
	_joy(JOY_BUTTON_DPAD_DOWN)
	await _tree.create_timer(0.17).timeout
	_check(_input.menu_input == INPUT.MenuInput.JOYPAD and extras.has_focus() and _marker(extras), "D-pad seleciona")
	await _capture("foco-controle")
	_key(KEY_UP)
	_check(_input.menu_input == INPUT.MenuInput.KEYBOARD and load_game.has_focus() and _marker(load_game), "teclado assume do controle")
	_joy(JOY_BUTTON_DPAD_DOWN)
	_move(play.get_global_rect().get_center())
	_check(_input.menu_input == INPUT.MenuInput.MOUSE and not _marker(extras), "mouse assume diretamente do controle")
	for button: Button in [play, load_game, extras, play, audio]:
		_move(button.get_global_rect().get_center())
		await _tree.process_frame
	await _tree.create_timer(0.17).timeout
	_check(_input.menu_input == INPUT.MenuInput.MOUSE and is_zero_approx(_edge(play))
		and is_zero_approx(_edge(extras)) and _edge(audio) > 0.7, "hover rápido retorna aos estados corretos")
	_click(audio)
	_check(_music.is_menu_muted() and audio.tooltip_text.begins_with("Reativar"), "mute pelo mouse")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"MenuMusic")), "mute chega ao barramento")
	await _capture("audio-mutado")
	_click(audio)
	_check(not _music.is_menu_muted() and _menu_track.playing, "desmute preserva a trilha")
	var playback := _menu_track.get_playback_position()
	_click(extras)
	await _settle()
	_check(_in(EXTRAS) and _menu_track.playing, "Extras abre por clique e mantém o player")
	if DisplayServer.get_name() != "headless":
		_check(_menu_track.get_playback_position() >= playback, "trilha não reinicia entre menus")
	_key(KEY_ESCAPE)
	await _settle()
	_check(_in(MAIN), "Esc dos Extras volta ao principal")


func _check_quit() -> void:
	for step in 3:
		_key(KEY_DOWN)
	_check(_focused("Sair"), "teclado alcança Sair")
	if not _focused("Sair"):
		_tree.quit(1)
		return
	print("SAIR: confirmou a opção pelo teclado.")
	_key(KEY_ENTER)
	await _tree.create_timer(0.3).timeout
	printerr("FALHA: Sair não encerrou o jogo.")
	_tree.quit(1)


func _check_saves() -> void:
	_click(_tree.current_scene.get_node("Jogar"))
	await _settle()
	_check(_in(SAVES), "Jogar abre os slots")
	if not _in(SAVES):
		return
	for slot in range(1, 4):
		var card := _card(slot)
		_check(card.primary.text == "NOVO JOGO" and not card.erase.visible, "slot vazio %d utilizável" % slot)
	await _capture("saves-vazios")
	_key(KEY_ENTER)
	await _settle()
	_check(_in(PHASES + "Level_1.tscn") and _save.slot_has_data(1), "cria campanha real pelo primeiro slot")
	_check(not _menu_track.playing, "trilha do menu para na fase")
	if _in(PHASES + "Level_1.tscn"):
		_key(KEY_ESCAPE)
		_check(_tree.paused and _focused("Resume"), "pausa abre com foco em Continuar")
		await _capture("pausa")
		_key(KEY_DOWN)
		_key(KEY_DOWN)
		_check(_focused("Mute"), "controle de volume alcançável na pausa")
		_key(KEY_RIGHT)
		_check(_focused("Volume"), "slider alcançável pelo teclado")
		_key(KEY_LEFT)
		_check(_music.get_volume_percent() < 100, "slider ajusta a música")
		_key(KEY_ESCAPE)
		_check(not _tree.paused, "Esc retoma a fase")
		_key(KEY_ESCAPE)
		_key(KEY_DOWN)
		_key(KEY_ENTER)
		await _settle()
		_check(_in(MAIN) and not _tree.paused and _menu_track.playing, "pausa retorna ao menu e restaura a trilha")

	_save.select_slot(2)
	_save.on_stage_started(3)
	_save.select_slot(3)
	_save.on_stage_completed(5, 0)
	if not _in(MAIN):
		await _open(MAIN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _settle()
	_check(_in(SAVES), "Carregar abre os slots por teclado")
	if not _in(SAVES):
		return
	_check(_card(2).get_node("State").text == "EM ANDAMENTO"
		and "03" in _card(2).get_node("Progress/Current").text, "save em andamento mostra fase atual")
	_check(_card(3).get_node("State").text == "CONCLUÍDA", "campanha concluída recebe tratamento próprio")
	_check(_card(2).get_node("Progress/Markers/Phase3").theme_type_variation == &"CurrentStage",
		"fase atual possui marcador específico")
	await _capture("saves-preenchidos")

	var card_one := FileAccess.get_sha256("user://save_slot_1.json")
	var card_three := FileAccess.get_sha256("user://save_slot_3.json")
	_click(_card(2).erase)
	var dialog := _tree.current_scene.get_node("DeleteDialog") as ArcadeDialog
	_check(dialog.visible and _focused("OK"), "confirmação prioriza Cancelar")
	await _capture("apagar-save")
	_click(_card(1).primary)
	_check(_in(SAVES) and dialog.visible, "modal bloqueia cliques no fundo")
	_key(KEY_ESCAPE)
	_check(not dialog.visible and _save.slot_has_data(2) and _card(2).erase.has_focus(),
		"Esc cancela e devolve o foco à ação original")
	_click(_card(2).erase)
	_key(KEY_ENTER)
	_check(not dialog.visible and _save.slot_has_data(2), "Enter inicial cancela com segurança")
	_click(_card(2).erase)
	_key(KEY_RIGHT)
	_check(_focused("Confirm"), "confirmação destrutiva exige selecionar Apagar")
	_key(KEY_ENTER)
	_check(not _save.slot_has_data(2) and not dialog.visible and _card(2).primary.has_focus(),
		"confirmação apaga apenas o slot escolhido e restaura foco")
	_check(card_one == FileAccess.get_sha256("user://save_slot_1.json")
		and card_three == FileAccess.get_sha256("user://save_slot_3.json"), "outros saves ficam idênticos")
	_click(_card(1).primary)
	await _settle()
	_check(_in(PHASES + "Level_1.tscn") and _save.active_slot_id == 1, "continua de um slot ocupado")


func _check_routes() -> void:
	_save.clear_active_slot()
	await _open(MAIN)
	_joy(JOY_BUTTON_DPAD_DOWN)
	_joy(JOY_BUTTON_DPAD_DOWN)
	_joy(JOY_BUTTON_A)
	await _settle()
	_check(_in(EXTRAS), "controle confirma Extras sem mouse")
	if not _in(EXTRAS):
		await _open(EXTRAS)
	await _capture("extras")
	_joy(JOY_BUTTON_A)
	await _settle()
	_check(_in(CREDITS), "controle abre os créditos")
	await _capture("creditos")
	_joy(JOY_BUTTON_B)
	await _settle()
	_check(_in(EXTRAS), "créditos retornam aos Extras")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _settle()
	_check(_in(RANKING), "a galeria abre o Ranking Global")
	_key(KEY_ESCAPE)
	await _settle()
	_check(_in(EXTRAS), "Ranking retorna aos Extras")
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	var notice := _tree.current_scene.get_node_or_null("PopupOverlay") as ArcadeDialog
	_check(notice != null and notice.visible and _focused("OK"), "seleção indisponível informa o requisito")
	if notice != null and notice.visible:
		await _capture("aviso-selecao")
		_key(KEY_ESCAPE)
		_check(not notice.visible and _focused("SelecionarFase"), "aviso restaura foco")

	_save.select_slot(3)
	await _open(MAIN)
	_click(_tree.current_scene.get_node("Extras"))
	await _settle()
	_click(_tree.current_scene.get_node("CenterContainer/Opcoes/SelecionarFase"))
	await _settle()
	_check(_in(PICK) and _focused("Nivel1"), "campanha concluída libera seleção")
	if not _in(PICK):
		return
	_check(_tree.current_scene.get_node("CenterContainer/Niveis/Nivel5").focus_mode == Control.FOCUS_ALL,
		"Fase 5 acessível pelo teclado com o progresso correspondente")
	_move(Vector2(4, 4))
	await _capture("selecao-fases")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _settle()
	_check(_in(PHASES + "Level_2.tscn"), "inicia a fase escolhida")


func _check_layouts() -> void:
	for page in [MAIN, EXTRAS, PICK, SAVES, CREDITS]:
		await _open(page)
		var viewport := _tree.root.get_visible_rect()
		_check(viewport.size.is_equal_approx(Vector2(1280, 720)), "viewport-base de %s" % page.get_file())
		var target := _tree.current_scene.get_node_or_null("Voltar") as Button
		if target == null:
			target = _tree.current_scene.get_node("MusicMute") as Button
		_check(viewport.encloses(target.get_global_rect()), "rodapé visível em %s" % page.get_file())
		for child in _tree.current_scene.find_children("*", "Button", true, false):
			var button := child as Button
			if button.is_visible_in_tree():
				_check(viewport.encloses(button.get_global_rect()), "área clicável de " + str(button.name))

	if DisplayServer.get_name() != "headless":
		_tree.root.mode = Window.MODE_WINDOWED
		_tree.root.position = Vector2i(0, 0)
		_tree.root.size = Vector2i(960, 540)
		await _open(PICK)
		_move(Vector2(4, 4))
		await _capture("selecao-fases-reduzida")
		var row := _tree.current_scene.get_node("CenterContainer/Niveis") as HBoxContainer
		var viewport := _tree.root.get_visible_rect()
		for card: Control in row.get_children():
			_check(viewport.encloses(card.get_global_rect()), "card inteiro no modo janela reduzida")


func _open(page: String) -> void:
	var error := _tree.change_scene_to_file(page)
	_check(error == OK, "carrega " + page.get_file())
	if error == OK:
		await _tree.scene_changed
		await _settle()


func _in(page: String) -> bool:
	return is_instance_valid(_tree.current_scene) and _tree.current_scene.scene_file_path == page


func _card(slot: int) -> SaveMenuCard:
	return _tree.current_scene.get_node("CenterContainer/Slots/Save%dSlot" % slot) as SaveMenuCard


func _marker(button: Button) -> bool:
	return button.get_node("Feedback/Marker").visible


func _edge(button: Button) -> float:
	return button.get_node("Feedback/Edge").self_modulate.a


func _focused(button_name: StringName) -> bool:
	var button := _tree.root.gui_get_focus_owner()
	return button != null and button.name == button_name


func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = point - _pointer
	_pointer = point
	_tree.root.push_input(motion, true)


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	_move(point)
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	_tap(event)


func _joy(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	_tap(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	_tap(event)


func _tap(event: InputEvent) -> void:
	event.pressed = true
	_tree.root.push_input(event, true)
	var release := event.duplicate() as InputEvent
	release.pressed = false
	_tree.root.push_input(release, true)


func _settle() -> void:
	await _tree.process_frame
	await _tree.process_frame


func _capture(filename: String) -> void:
	if _output.is_empty():
		return
	await _tree.create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var image := _tree.root.get_texture().get_image()
	_check(image.save_png(_output.path_join(filename + ".png")) == OK, "captura " + filename)


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FALHA: ", description)
