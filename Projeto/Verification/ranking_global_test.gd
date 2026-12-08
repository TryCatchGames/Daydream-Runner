extends SceneTree
## Use o mesmo APPDATA isolado do runner de leaderboard. Para capturar imagens,
## execute com renderização e aponte DAYDREAM_RANKING_PREVIEW_DIR para uma pasta existente.

const SCREEN := "res://Scenes/Menus/ranking_global.tscn"
const EXTRAS := "res://Scenes/Menus/extras.tscn"
const RANKING_FILE := "user://global_ranking.json"
const BASE_SIZE := Vector2i(1280, 720)
const RECORDS := [
	{"initials": "TOP", "score": 18400},
	{"initials": "007", "score": 8924},
	{"initials": "A1B", "score": 8924},
	{"initials": "123", "score": 570},
	{"initials": "000", "score": 0},
]
const LARGE_RECORD := {"initials": "MAX", "score": 9223372036854775807}

var _checks := 0
var _failures := 0
var _output_dir := ""
var _view: SubViewport
var _screen: Control


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var test_dir := OS.get_environment("DAYDREAM_RANKING_TEST_USER_DIR").replace("\\", "/")
	if test_dir.is_empty() or test_dir != OS.get_user_data_dir():
		printerr("user:// precisa apontar para o diretório isolado do teste.")
		quit(2)
		return

	_output_dir = OS.get_environment("DAYDREAM_RANKING_PREVIEW_DIR")
	var had_ranking := FileAccess.file_exists(RANKING_FILE)
	var ranking_hash := FileAccess.get_sha256(RANKING_FILE) if had_ranking else ""
	var packed := load(SCREEN) as PackedScene
	_view = SubViewport.new()
	_view.size = BASE_SIZE
	_view.size_2d_override = BASE_SIZE
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_screen = packed.instantiate() as Control
	_view.add_child(_screen)
	_check(_card(5).surface.modulate.a == 0.0, "último card começa oculto antes da entrada")
	await create_timer(0.19).timeout
	_check(_card(1).surface.modulate.a > _card(5).surface.modulate.a, "entrada escalonada")
	await create_timer(0.33).timeout
	for stage in range(1, 6):
		_check(_card(stage).surface.modulate.a == 1.0, "card %d termina a entrada" % stage)
		_check(_card(stage).surface.position.is_equal_approx(Vector2.ZERO), "entrada alinha o card %d" % stage)

	var saved_rankings := {}
	var save_manager := root.get_node("SaveManager")
	for stage in range(1, 6):
		saved_rankings[stage] = save_manager.get_ranking(stage)
	_verify_rows(saved_rankings, "dados lidos pelo SaveManager")

	_screen.set_rankings({})
	_verify_rows({}, "todos vazios")
	await _capture("ranking-global-vazio")
	_screen.set_rankings({3: RECORDS})
	_verify_rows({3: RECORDS}, "uma fase preenchida")
	var single := {}
	var full := {}
	for stage in range(1, 6):
		single[stage] = [RECORDS[stage - 1]]
		var phase_rows: Array[Dictionary] = []
		for index in RECORDS.size():
			phase_rows.append({
				"initials": RECORDS[(index + stage - 1) % RECORDS.size()].initials,
				"score": RECORDS[index].score + (stage - 1) * 2895,
			})
		full[stage] = phase_rows
	_screen.set_rankings(single)
	_verify_rows(single, "um registro por fase")
	var mixed := {1: RECORDS.slice(0, 3), 2: [LARGE_RECORD], 4: RECORDS, 5: RECORDS.slice(0, 2)}
	_screen.set_rankings(mixed)
	_verify_rows(mixed, "vazio, parcial, completo e pontuação de 19 dígitos")
	await _settle()
	_verify_layout("1280 × 720 / misto")
	await _capture("ranking-global-misto")

	_screen.set_rankings(full)
	_verify_rows(full, "25 registros")
	for resolution: Vector2i in [BASE_SIZE, Vector2i(960, 540), Vector2i(1920, 1080)]:
		_view.size = resolution
		await _settle()
		_verify_layout(str(resolution))
		await _capture("ranking-global-%dx%d" % [resolution.x, resolution.y])
	_view.size = BASE_SIZE
	await _settle()
	await _verify_hover()
	await _verify_button()
	_view.queue_free()
	await _verify_navigation()
	_check(FileAccess.file_exists(RANKING_FILE) == had_ranking, "abrir a tela não cria nem apaga o JSON")
	if had_ranking:
		_check(FileAccess.get_sha256(RANKING_FILE) == ranking_hash, "JSON isolado permanece idêntico")
	print("RANKING GLOBAL: %d verificações, %d falhas" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _card(stage: int) -> GlobalRankingCard:
	return _screen.get_node("%%Fase%d" % stage) as GlobalRankingCard


func _verify_rows(rankings: Dictionary, context: String) -> void:
	for stage in range(1, 6):
		var card := _card(stage)
		var entries: Array = rankings.get(stage, [])
		var rows := card.get_node("%Rows") as VBoxContainer
		_check(card.get_node("%Empty").visible == entries.is_empty(), "%s: vazio da fase %d" % [context, stage])
		_check(card.get_node("%Table").visible != entries.is_empty(), "%s: tabela da fase %d" % [context, stage])
		_check(rows.get_child_count() == 5, "%s: cinco lugares na fase %d" % [context, stage])
		for index in rows.get_child_count():
			var row := rows.get_child(index)
			var filled := index < entries.size()
			var nickname: String = entries[index].initials if filled else "---"
			var score := "%06d" % entries[index].score if filled else "------"
			var correct: bool = row.get_node("%Position").text == "%02d" % (index + 1)
			correct = correct and row.get_node("%Nickname").text == nickname
			correct = correct and row.get_node("%Score").text == score
			correct = correct and (row.get_node("%Medal").texture != null) == (filled and index < 3)
			_check(correct, "%s: conteúdo da fase %d, linha %d" % [context, stage, index + 1])


func _verify_layout(context: String) -> void:
	var visible_rect := Rect2(Vector2.ZERO, Vector2(BASE_SIZE))
	var previous := Rect2()
	for stage in range(1, 6):
		var card := _card(stage)
		var bounds := card.get_global_rect()
		var title := card.get_node("%StageName") as Label
		var icon := card.get_node("%StageIcon") as TextureRect
		_check(visible_rect.encloses(bounds) and bounds.size == _card(1).size, "%s: dimensões da fase %d" % [context, stage])
		_check(bounds.encloses(icon.get_global_rect()) and bounds.encloses(title.get_global_rect()),
			"%s: ícone e nome da fase %d na moldura" % [context, stage])
		_check(_text_fits(title), "%s: nome da fase %d cabe" % [context, stage])
		if stage in [2, 3, 5]:
			_check(bounds.position.y == previous.position.y and bounds.position.x > previous.end.x,
				"%s: fase %d alinhada na fileira" % [context, stage])
		previous = bounds
		for row in card.get_node("%Rows").get_children():
			if not row.is_visible_in_tree():
				continue
			var score := row.get_node("%Score") as Label
			var columns_score := card.get_node("Surface/Table/ColumnMargins/Columns/Score") as Label
			_check(bounds.encloses(row.get_global_rect()), "%s: fase %d, %s na moldura" % [context, stage, row.name])
			_check(_text_fits(score) and score.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT
				and is_equal_approx(score.get_global_rect().end.x, columns_score.get_global_rect().end.x),
				"%s: fase %d, %s com pontuação inteira alinhada" % [context, stage, row.name])
	for endpoints in [[1, 3], [4, 5]]:
		var left := _card(endpoints[0]).get_global_rect().position.x
		var right := _card(endpoints[1]).get_global_rect().end.x
		_check(is_equal_approx(left + right, BASE_SIZE.x), "%s: fileira centralizada" % context)


func _text_fits(label: Label) -> bool:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= label.size.x


func _verify_hover() -> void:
	for stage in [1, 5, 2, 4, 3]:
		_move_mouse(_view, _card(stage).get_global_rect().get_center())
		await process_frame
	for stage in range(1, 6):
		var card := _card(stage)
		var rect := card.get_global_rect()
		var outside := Vector2(8, 8)
		for repeat in 3:
			_move_mouse(_view, rect.get_center())
			_move_mouse(_view, outside)
		_move_mouse(_view, rect.get_center())
		await create_timer(card.hover_duration + 0.045).timeout
		for other_stage in range(1, 6):
			var other := _card(other_stage)
			var alpha: float = other.get_node("%Highlight").self_modulate.a
			var expected := other.hover_strength if other_stage == stage else 0.0
			_check(is_equal_approx(alpha, expected), "hover termina corretamente no card %d → %d" % [stage, other_stage])
		_check(rect == card.get_global_rect(), "hover não redimensiona ou move card %d" % stage)
	_move_mouse(_view, _card(2).get_global_rect().get_center())
	await create_timer(0.22).timeout
	await _capture("ranking-global-hover")
	_move_mouse(_view, Vector2(8, 8))
	await create_timer(0.22).timeout
	_check(is_zero_approx(_card(2).get_node("%Highlight").self_modulate.a), "hover retorna ao estado normal")


func _verify_button() -> void:
	var back := _screen.get_node("%Voltar") as Button
	var point := back.get_global_rect().get_center()
	_check(back.has_focus() and back.get_draw_mode() == BaseButton.DRAW_NORMAL, "VOLTAR normal com foco")
	_move_mouse(_view, point)
	_check(back.get_draw_mode() == BaseButton.DRAW_HOVER, "VOLTAR com hover")
	_send_mouse_button(_view, point, true)
	_check(back.get_draw_mode() == BaseButton.DRAW_PRESSED, "VOLTAR pressionado")
	await _capture("ranking-global-botao")
	_move_mouse(_view, Vector2(8, 8))
	_send_mouse_button(_view, Vector2(8, 8), false)
	back.disabled = true
	_check(back.get_draw_mode() == BaseButton.DRAW_DISABLED, "estilo de VOLTAR desabilitado")


func _verify_navigation() -> void:
	change_scene_to_file(EXTRAS)
	await scene_changed
	for route in ["Esc na entrada", "Esc durante hover", "Enter", "clique", "A do controle", "B do controle"]:
		if route.ends_with("controle"):
			_send_joy_button(JOY_BUTTON_DPAD_DOWN)
			_send_joy_button(JOY_BUTTON_A)
		else:
			_send_key(KEY_DOWN)
			_send_key(KEY_ENTER)
		await _settle()
		var opened := is_instance_valid(current_scene) and current_scene.scene_file_path == SCREEN
		_check(opened, "abre o ranking pelo menu Extras para testar " + route)
		if not opened:
			change_scene_to_file(EXTRAS)
			await scene_changed
			continue
		var back := current_scene.get_node("%Voltar") as Button
		_check(back.has_focus(), "VOLTAR já recebe foco ao abrir")
		match route:
			"Esc na entrada":
				_send_key(KEY_ESCAPE)
			"Esc durante hover":
				var card := current_scene.get_node("%Fase3") as GlobalRankingCard
				await _settle()
				_move_mouse(root, card.get_global_rect().get_center())
				await create_timer(0.05).timeout
				var highlight := card.get_node("%Highlight") as CanvasItem
				_check(highlight.self_modulate.a > 0.0 and highlight.self_modulate.a < card.hover_strength,
					"Esc é enviado durante a transição de hover")
				_send_key(KEY_ESCAPE)
			"Enter":
				_send_key(KEY_ENTER)
			"clique":
				await _settle()
				var point := back.get_global_rect().get_center()
				_move_mouse(root, point)
				_send_mouse_button(root, point, true)
				_send_mouse_button(root, point, false)
			"A do controle":
				_send_joy_button(JOY_BUTTON_A)
			"B do controle":
				_send_joy_button(JOY_BUTTON_B)
		await _settle()
		_check(is_instance_valid(current_scene) and current_scene.scene_file_path == EXTRAS,
			"%s retorna ao menu Extras" % route)
		if not is_instance_valid(current_scene) or current_scene.scene_file_path != EXTRAS:
			change_scene_to_file(EXTRAS)
			await scene_changed


func _move_mouse(viewport: Viewport, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	viewport.push_input(event, true)


func _send_mouse_button(viewport: Viewport, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	viewport.push_input(event, true)


func _send_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)


func _send_joy_button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventJoypadButton
	release.pressed = false
	root.push_input(release, true)


func _settle() -> void:
	await process_frame
	await process_frame


func _capture(name: String) -> void:
	if _output_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	_check(image.save_png(_output_dir.path_join(name + ".png")) == OK, "captura " + name)


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FALHA: ", description)
