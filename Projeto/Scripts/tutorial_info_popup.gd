extends Control

const TutorialKeycap := preload("res://Scripts/tutorial_keycap.gd")
const FONT := preload("res://Sprites/Fonts/PressStart2P-Regular.ttf")

signal dismissed

var _title: Label
var _explanation: Label
var _rows: VBoxContainer
var _footer: Label
var _keyboard_only_dismissal := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_popup()
	hide()


func open_popup(
	title_text: String,
	explanation_text: String,
	input_rows: Array[Dictionary] = [],
	keyboard_only_dismissal: bool = false
) -> void:
	_title.text = title_text
	_explanation.text = explanation_text
	_keyboard_only_dismissal = keyboard_only_dismissal
	_footer.text = (
		"APERTE ENTER OU ESPAÇO PARA CONTINUAR"
		if keyboard_only_dismissal
		else "APERTE ENTER / A OU CLIQUE PARA CONTINUAR"
	)
	for child in _rows.get_children():
		child.free()
	for row in input_rows:
		_add_input_row(row)
	show()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key_event := event as InputEventKey
	var confirm_keyboard := (
		key_event != null
		and key_event.is_pressed()
		and not key_event.echo
		and key_event.is_action(&"ui_accept")
	)
	if confirm_keyboard:
		_dismiss()
		return
	if _keyboard_only_dismissal:
		return
	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		_dismiss()
	elif event is InputEventJoypadButton and event.is_pressed() and event.button_index == JOY_BUTTON_A:
		_dismiss()


func _build_popup() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.07, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("24243b")
	panel_style.border_color = Color("f2c66d")
	panel_style.set_border_width_all(4)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 30.0
	panel_style.content_margin_top = 24.0
	panel_style.content_margin_right = 30.0
	panel_style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)

	_title = _make_label("", 21, Color("ffe08a"))
	content.add_child(_title)

	_explanation = _make_label("", 13, Color("f5f0e7"))
	_explanation.custom_minimum_size = Vector2(780.0, 64.0)
	_explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_explanation)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	content.add_child(_rows)

	_footer = _make_label("", 10, Color("a7d8cb"))
	content.add_child(_footer)


func _add_input_row(row: Dictionary) -> void:
	var container := HBoxContainer.new()
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 12)
	_rows.add_child(container)

	var description := _make_label(str(row.get("label", "")), 10, Color("ffe08a"))
	description.custom_minimum_size.x = 300.0
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	container.add_child(description)

	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 8)
	container.add_child(keys)
	var key_labels: Array[String] = []
	if row.has("action"):
		key_labels = TutorialKeycap.get_action_key_labels(StringName(row["action"]))
	else:
		for value: Variant in row.get("keys", []):
			key_labels.append(str(value))
	for index in key_labels.size():
		if index > 0:
			var separator := _make_label(str(row.get("separator", "/")), 11, Color("f5f0e7"))
			keys.add_child(separator)
		keys.add_child(TutorialKeycap.create(key_labels[index]))


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _dismiss() -> void:
	get_viewport().set_input_as_handled()
	hide()
	var game_input := get_node_or_null("/root/GameInput")
	if game_input != null:
		game_input.call("discard_pending_gameplay_presses")
	dismissed.emit()
