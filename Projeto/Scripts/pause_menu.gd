extends CanvasLayer

const GameInputService := preload("res://Scripts/game_input.gd")
const MAIN_MENU := "res://Scenes/Menus/menu_principal.tscn"

var _previous_focus: Control

@onready var _game_input: GameInputService = get_node("/root/GameInput")
@onready var _hud := get_parent() as CanvasLayer
@onready var _resume_button: Button = %Resume


func _input(event: InputEvent) -> void:
	var cancel := event.is_action_pressed(&"ui_cancel")
	var toggle := event.is_action_pressed(&"pausar") or (event is InputEventKey and cancel)
	if not toggle and not (visible and cancel):
		return
	if visible:
		get_viewport().set_input_as_handled()
		_resume()
	elif not get_tree().paused and (_hud == null or _hud.visible):
		get_viewport().set_input_as_handled()
		_previous_focus = get_viewport().gui_get_focus_owner()
		get_tree().paused = true
		show()
		_resume_button.grab_focus()


func _resume() -> void:
	_game_input.discard_pending_gameplay_presses()
	hide()
	get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null


func _return_to_menu() -> void:
	var error := get_tree().change_scene_to_file(MAIN_MENU)
	if error != OK:
		push_error("Falha ao carregar o menu principal: %s" % error_string(error))


func _exit_tree() -> void:
	# A troca de cena remove o menu de pausa antes de iniciar a próxima cena.
	if visible:
		get_tree().paused = false


func _on_sair_pressed() -> void:
	get_tree().quit()
