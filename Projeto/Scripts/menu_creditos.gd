extends Control


func _ready() -> void:
	$Voltar.pressed.connect(_return_to_extras)
	$Voltar.grab_focus()
	MenuEntrance.reveal(self, [$Header, $Team, $Voltar])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_extras()


func _return_to_extras() -> void:
	get_tree().change_scene_to_file("res://Scenes/Menus/extras.tscn")
