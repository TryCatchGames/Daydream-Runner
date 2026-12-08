extends Control

const MAIN := "res://Scenes/Menus/menu_principal.tscn"
const EXTRAS := "res://Scenes/Menus/extras.tscn"
const PHASES := "res://Scenes/Menus/selecao_fases.tscn"
const RANKING := "res://Scenes/Menus/ranking_global.tscn"

@onready var _options: Control = $CenterContainer
@onready var _back: Button = $Voltar
@onready var _notice := get_node_or_null("PopupOverlay") as ArcadeDialog


func _ready() -> void:
	var row := _options.get_child(0)
	var entries := row.get_children()
	for entry: Button in entries:
		entry.pressed.connect(_select.bind(entry))
	_back.pressed.connect(_return_to_parent)
	if _notice:
		_notice.dismissed.connect(_close_notice)
	else:
		_configure_final_stage(row)
	(entries[0] as Button).grab_focus()
	MenuEntrance.reveal(self, [$Header] + entries + [_back])


func _configure_final_stage(row: Node) -> void:
	var final_stage := row.get_node("Nivel5") as Button
	if not SaveManager.is_stage_unlocked(5):
		return
	var previous := row.get_node("Nivel4") as Button
	final_stage.focus_mode = Control.FOCUS_ALL
	previous.focus_neighbor_right = previous.get_path_to(final_stage)
	previous.focus_neighbor_bottom = previous.get_path_to(final_stage)
	_back.focus_neighbor_top = _back.get_path_to(final_stage)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _notice and _notice.visible:
		_close_notice()
	else:
		_return_to_parent()


func _select(button: Button) -> void:
	match button.name:
		"Creditos":
			get_tree().change_scene_to_file("res://Scenes/Menus/créditos.tscn")
		"Ranking":
			get_tree().change_scene_to_file(RANKING)
		"SelecionarFase":
			if bool(get_tree().get_meta("terminou", false)):
				get_tree().change_scene_to_file(PHASES)
			else:
				_open_notice()
		_:
			var stage := String(button.name).trim_prefix("Nivel").to_int()
			get_tree().change_scene_to_file("res://Scenes/Fases/Level_%d.tscn" % stage)


func _open_notice() -> void:
	_options.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_back.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_notice.present("A seleção de fases é liberada após a conclusão da aventura.")


func _close_notice() -> void:
	_notice.hide()
	_options.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_back.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	$CenterContainer/Opcoes/SelecionarFase.grab_focus()


func _return_to_parent() -> void:
	get_tree().change_scene_to_file(MAIN if _notice else EXTRAS)
