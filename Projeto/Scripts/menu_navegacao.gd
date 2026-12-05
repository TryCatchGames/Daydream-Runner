extends Control

const HOVER_SCALE := 1.08
const HOVER_ANIMATION_DURATION := 0.14
const WOBBLE_ANGLE := deg_to_rad(3.0)
const WOBBLE_SPEED := 3.0

var menu_buttons: Array[Button] = []
var button_status_labels: Dictionary = {}
var button_hover_tweens: Dictionary = {}
var button_wobble_times: Dictionary = {}

@onready var _back: Button = $Voltar
@onready var _options: CenterContainer = $CenterContainer
@onready var _notice := get_node_or_null("PopupOverlay") as Control


func _ready() -> void:
	var final_stage := get_node_or_null("CenterContainer/Niveis/Nivel5") as Button
	if final_stage != null and SaveManager.is_stage_unlocked(5):
		var previous := final_stage.get_node("../Nivel4") as Button
		final_stage.disabled = false
		final_stage.focus_mode = Control.FOCUS_ALL
		final_stage.focus_neighbor_top = final_stage.get_path_to(previous)
		final_stage.focus_neighbor_bottom = final_stage.get_path_to(_back)
		previous.focus_neighbor_bottom = previous.get_path_to(final_stage)
		_back.focus_neighbor_top = _back.get_path_to(final_stage)
	_collect_buttons(self)
	for button in menu_buttons:
		button_wobble_times[button] = randf_range(0.0, TAU)
		_update_button_pivot(button)
		var status_label := button.get_parent().get_node_or_null(
			"Status" + String(button.name)
		) as Label
		if status_label != null:
			button_status_labels[button] = status_label
			_update_label_pivot(status_label)
			status_label.resized.connect(_update_label_pivot.bind(status_label))
		button.resized.connect(_update_button_pivot.bind(button))
		button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
		button.mouse_exited.connect(_on_button_mouse_exited.bind(button))
		button.pressed.connect(_on_button_pressed.bind(button))
	for button in menu_buttons:
		if not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			break


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _notice != null and _notice.visible:
		_set_notice_open(false)
	else:
		_on_button_pressed(_back)


func _process(delta: float) -> void:
	for button in menu_buttons:
		if is_instance_valid(button):
			button_wobble_times[button] += delta
			var wobble := sin(button_wobble_times[button] * WOBBLE_SPEED) * WOBBLE_ANGLE
			button.rotation = wobble
			if button_status_labels.has(button):
				var status_label: Label = button_status_labels[button]
				if is_instance_valid(status_label):
					status_label.rotation = wobble
					status_label.scale = button.scale


func _collect_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			menu_buttons.append(child as Button)
		_collect_buttons(child)


func _on_button_pressed(button: Button) -> void:
	match button.name:
		"Creditos":
			get_tree().change_scene_to_file(_credits_scene_path())
		"Ranking":
			get_tree().change_scene_to_file("res://Scenes/Menus/ranking_global.tscn")
		"SelecionarFase":
			if bool(get_tree().get_meta("terminou", false)):
				get_tree().change_scene_to_file("res://Scenes/Menus/selecao_fases.tscn")
			else:
				_set_notice_open(true)
		"Voltar":
			if name == "SelecaoFases":
				get_tree().change_scene_to_file("res://Scenes/Menus/extras.tscn")
			else:
				get_tree().change_scene_to_file("res://Scenes/Menus/menu_principal.tscn")
		"OK":
			_set_notice_open(false)
		"Nivel1":
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_1.tscn")
		"Nivel2":
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_2.tscn")
		"Nivel3":
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_3.tscn")
		"Nivel4":
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_4.tscn")
		"Nivel5":
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_5.tscn")


func _set_notice_open(open: bool) -> void:
	_notice.visible = open
	var behavior := Control.FOCUS_BEHAVIOR_DISABLED if open else Control.FOCUS_BEHAVIOR_INHERITED
	_options.focus_behavior_recursive = behavior
	_back.focus_behavior_recursive = behavior
	var target: Control = %OK if open else %SelecionarFase
	target.grab_focus()


func _credits_scene_path() -> String:
	return "res://Scenes/Menus/cr" + String.chr(233) + "ditos.tscn"


func _update_button_pivot(button: Button) -> void:
	button.pivot_offset = button.size * 0.5


func _update_label_pivot(label: Label) -> void:
	label.pivot_offset = label.size * 0.5


func _on_button_mouse_entered(button: Button) -> void:
	_animate_button_scale(button, HOVER_SCALE)


func _on_button_mouse_exited(button: Button) -> void:
	_animate_button_scale(button, 1.0)


func _animate_button_scale(button: Button, target_scale: float) -> void:
	if button_hover_tweens.has(button):
		var previous_tween: Tween = button_hover_tweens[button]
		if previous_tween.is_running():
			previous_tween.kill()

	var tween := create_tween()
	button_hover_tweens[button] = tween
	tween.tween_property(
		button,
		"scale",
		Vector2.ONE * target_scale,
		HOVER_ANIMATION_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
