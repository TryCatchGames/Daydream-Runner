extends Control

const CAMPAIGN_CREDITS := &"campaign_credits"
const CREDITS := "res://Scenes/Menus/créditos.tscn"
const MAIN_MENU := "res://Scenes/Menus/menu_principal.tscn"
const EXTRAS := "res://Scenes/Menus/extras.tscn"

var _return_scene := EXTRAS


static func open_from_campaign(tree: SceneTree) -> void:
	tree.set_meta(CAMPAIGN_CREDITS, true)
	var error := tree.change_scene_to_file(CREDITS)
	if error != OK:
		tree.remove_meta(CAMPAIGN_CREDITS)
		push_error("Não foi possível abrir os créditos: %s" % error_string(error))


func _ready() -> void:
	if get_tree().has_meta(CAMPAIGN_CREDITS):
		_return_scene = MAIN_MENU
		get_tree().remove_meta(CAMPAIGN_CREDITS)
	$Voltar.pressed.connect(_return)
	$Voltar.grab_focus()
	MenuEntrance.reveal(self, [$Header, $Team, $Voltar])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return()


func _return() -> void:
	get_tree().change_scene_to_file(_return_scene)
