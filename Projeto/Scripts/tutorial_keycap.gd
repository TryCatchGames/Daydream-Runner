extends PanelContainer

const FONT := preload("res://Sprites/Fonts/PressStart2P-Regular.ttf")


static func get_action_key_labels(action: StringName) -> Array[String]:
	var labels: Array[String] = []
	for event in InputMap.action_get_events(action):
		if not event is InputEventKey:
			continue
		var label := get_key_label(event as InputEventKey)
		if not label.is_empty() and not labels.has(label):
			labels.append(label)
	return labels


static func get_key_label(event: InputEventKey) -> String:
	var code := event.physical_keycode if event.physical_keycode != 0 else event.keycode
	match code:
		KEY_SPACE:
			return "SPACE"
		KEY_UP:
			return "↑"
		KEY_DOWN:
			return "↓"
		KEY_LEFT:
			return "←"
		KEY_RIGHT:
			return "→"
		KEY_SHIFT:
			return "SHIFT"
		KEY_ENTER, KEY_KP_ENTER:
			return "ENTER"
		KEY_TAB:
			return "TAB"
		KEY_ESCAPE:
			return "ESC"
	return OS.get_keycode_string(code).to_upper()


static func create(label_text: String, width: float = 0.0) -> PanelContainer:
	var cap := PanelContainer.new()
	var content_width := maxf(width, maxf(58.0, label_text.length() * 12.0 + 26.0))
	cap.custom_minimum_size = Vector2(content_width, 48.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("343942")
	style.border_color = Color("aeb7c7")
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.8)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0.0, 4.0)
	style.content_margin_left = 7.0
	style.content_margin_top = 5.0
	style.content_margin_right = 7.0
	style.content_margin_bottom = 5.0
	cap.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("f5f4ee"))
	cap.add_child(label)
	return cap
