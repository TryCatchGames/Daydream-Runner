extends Control

const TutorialKeycap := preload("res://Scripts/tutorial_keycap.gd")
const FONT := preload("res://Sprites/Fonts/PressStart2P-Regular.ttf")
const PLAYER_IMAGE := preload("res://Sprites/frames/Kunai-Idle/01kunai.png")
const ENEMY_ATLAS := preload("res://Sprites/frames/FlyingForestEnemies/Enemy3/Enemy3-No-Movement-In-Animation/Enemy3No-Move-Idle.png")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_popup()
	hide()


func _build_popup() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.07, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -430.0
	panel.offset_top = -280.0
	panel.offset_right = 430.0
	panel.offset_bottom = 280.0
	panel.custom_minimum_size = Vector2(860.0, 560.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("24243b")
	panel_style.border_color = Color("f2c66d")
	panel_style.set_border_width_all(4)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 30.0
	panel_style.content_margin_top = 22.0
	panel_style.content_margin_right = 30.0
	panel_style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)

	var title := Label.new()
	title.text = "BATALHA NO SEMÁFORO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("ffe08a"))
	content.add_child(title)

	content.add_child(_build_battle_illustration())

	var explanation := Label.new()
	explanation.text = "Na parada do semáforo, derrote os inimigos antes que o tempo acabe.\nA batalha e o cronômetro começam quando você atacar."
	explanation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	explanation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size = Vector2(0.0, 86.0)
	explanation.add_theme_font_override("font", FONT)
	explanation.add_theme_font_size_override("font_size", 13)
	explanation.add_theme_color_override("font_color", Color("f5f0e7"))
	content.add_child(explanation)

	var attack_row := HBoxContainer.new()
	attack_row.alignment = BoxContainer.ALIGNMENT_CENTER
	attack_row.add_theme_constant_override("separation", 12)
	content.add_child(attack_row)

	var attack_label := _make_label("ATAQUE:", 13, Color("ffe08a"))
	attack_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	attack_row.add_child(attack_label)
	var keyboard_labels := TutorialKeycap.get_action_key_labels(&"attack")
	for index in keyboard_labels.size():
		if index > 0:
			attack_row.add_child(_make_label("/", 14, Color("f5f0e7")))
		attack_row.add_child(TutorialKeycap.create(keyboard_labels[index]))
	attack_row.add_child(_make_label("OU", 12, Color("f5f0e7")))
	attack_row.add_child(TutorialKeycap.create("LMB", 92.0))

	var footer := _make_label("ATAQUE PARA COMEÇAR", 11, Color("a7d8cb"))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(footer)


func _build_battle_illustration() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0.0, 164.0)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("203a49")
	frame_style.border_color = Color("648d9b")
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(8)
	frame_style.content_margin_left = 22.0
	frame_style.content_margin_top = 10.0
	frame_style.content_margin_right = 22.0
	frame_style.content_margin_bottom = 10.0
	frame.add_theme_stylebox_override("panel", frame_style)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	frame.add_child(row)
	row.add_child(_build_traffic_light())
	row.add_child(_build_character(PLAYER_IMAGE, "NINJINHA"))
	row.add_child(_make_label("VS", 18, Color("ffe08a")))

	var enemy_texture := AtlasTexture.new()
	enemy_texture.atlas = ENEMY_ATLAS
	enemy_texture.region = Rect2(0.0, 0.0, 64.0, 64.0)
	row.add_child(_build_character(enemy_texture, "DEMÔNIO"))
	return frame


func _build_character(texture: Texture2D, caption: String) -> VBoxContainer:
	var character := VBoxContainer.new()
	character.alignment = BoxContainer.ALIGNMENT_CENTER
	character.add_theme_constant_override("separation", 2)
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(98.0, 106.0)
	character.add_child(image)
	var name_label := _make_label(caption, 8, Color("f5f0e7"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	character.add_child(name_label)
	return character


func _build_traffic_light() -> VBoxContainer:
	var section := VBoxContainer.new()
	section.alignment = BoxContainer.ALIGNMENT_CENTER
	section.add_theme_constant_override("separation", 5)
	var signal_box := PanelContainer.new()
	signal_box.custom_minimum_size = Vector2(52.0, 112.0)
	var signal_style := StyleBoxFlat.new()
	signal_style.bg_color = Color("171a26")
	signal_style.border_color = Color("8995a5")
	signal_style.set_border_width_all(2)
	signal_style.set_corner_radius_all(10)
	signal_style.content_margin_left = 10.0
	signal_style.content_margin_top = 8.0
	signal_style.content_margin_right = 10.0
	signal_style.content_margin_bottom = 8.0
	signal_box.add_theme_stylebox_override("panel", signal_style)
	var lights := VBoxContainer.new()
	lights.alignment = BoxContainer.ALIGNMENT_CENTER
	lights.add_theme_constant_override("separation", 5)
	for color in [Color("ed6262"), Color("f1c85b"), Color("71ce84")]:
		var light := PanelContainer.new()
		light.custom_minimum_size = Vector2(27.0, 27.0)
		var light_style := StyleBoxFlat.new()
		light_style.bg_color = color
		light_style.set_corner_radius_all(16)
		light.add_theme_stylebox_override("panel", light_style)
		lights.add_child(light)
	signal_box.add_child(lights)
	section.add_child(signal_box)
	var caption := _make_label("SEMÁFORO", 7, Color("f5f0e7"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section.add_child(caption)
	return section


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
