extends Control

const MENU_PRINCIPAL := "res://Scenes/Menus/menu_principal.tscn"
const STAGE_PATHS: Array[String] = [
	"res://Scenes/Fases/Level_1.tscn",
	"res://Scenes/Fases/Level_2.tscn",
	"res://Scenes/Fases/Level_3.tscn",
	"res://Scenes/Fases/Level_4.tscn",
	"res://Scenes/Fases/Level_5.tscn",
]

@onready var _back: Button = $Voltar
@onready var _slots: VBoxContainer = $CenterContainer/Slots

var _delete_dialog: ConfirmationDialog
var _pending_delete_slot := 0


func _ready() -> void:
	_back.pressed.connect(_return_to_menu)
	for slot_id in range(1, SaveManager.SLOT_COUNT + 1):
		var button := _slots.get_node("Save%dSlot/Save%d" % [slot_id, slot_id]) as Button
		button.pressed.connect(_select_slot.bind(slot_id))
	_create_delete_dialog()
	_refresh_slots()
	var first_slot := get_node("CenterContainer/Slots/Save1Slot/Save1") as Button
	first_slot.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _refresh_slots() -> void:
	for slot_id in range(1, SaveManager.SLOT_COUNT + 1):
		var button := _slots.get_node("Save%dSlot/Save%d" % [slot_id, slot_id]) as Button
		var status := _slots.get_node("Save%dSlot/StatusSave%d" % [slot_id, slot_id]) as Label
		var data := SaveManager.get_slot_data(slot_id)
		var has_data := bool(data.get("has_data", false))
		button.disabled = false
		button.focus_mode = Control.FOCUS_ALL
		button.text = "SAVE %d - %s" % [slot_id, "CONTINUAR" if has_data else "NOVO JOGO"]
		status.text = _slot_status(data)
		var delete_row := button.get_parent().get_node_or_null("DeleteRow") as HBoxContainer
		if delete_row == null:
			delete_row = HBoxContainer.new()
			delete_row.name = "DeleteRow"
			delete_row.alignment = BoxContainer.ALIGNMENT_CENTER
			button.get_parent().add_child(delete_row)
			var delete_button := Button.new()
			delete_button.name = "DeleteSave%d" % slot_id
			delete_button.text = "APAGAR SAVE"
			delete_button.custom_minimum_size = Vector2(190, 27)
			delete_button.focus_mode = Control.FOCUS_ALL
			delete_button.add_theme_font_override("font", button.get_theme_font("font"))
			delete_button.add_theme_font_size_override("font_size", 12)
			for state in ["normal", "pressed", "hover", "disabled", "focus"]:
				delete_button.add_theme_stylebox_override(
					state, button.get_theme_stylebox(state)
				)
			delete_button.add_theme_color_override("font_color", Color(1.0, 0.72, 0.62))
			delete_button.pressed.connect(_request_delete.bind(slot_id))
			delete_row.add_child(delete_button)
		delete_row.visible = has_data


func _slot_status(data: Dictionary) -> String:
	if not bool(data.get("has_data", false)):
		return "Vazio - clique para iniciar uma campanha"
	var last_played := _format_last_played(str(data.get("last_played", "")))
	if bool(data.get("completed_game", false)):
		return "Concluída - Fase 5%s" % last_played
	return "Fase %d/%d%s" % [
		int(data.get("current_stage", 1)), SaveManager.TOTAL_STAGES, last_played
	]


func _format_last_played(timestamp: String) -> String:
	if timestamp.is_empty():
		return ""
	var parts := timestamp.split(" ")
	if parts.size() < 2:
		return " - " + timestamp
	var date_parts := parts[0].split("-")
	if date_parts.size() == 3:
		return " - %s/%s %s" % [date_parts[2], date_parts[1], parts[1].left(5)]
	return " - " + timestamp


func _select_slot(slot_id: int) -> void:
	if not SaveManager.select_slot(slot_id):
		return
	var data := SaveManager.get_slot_data(slot_id)
	var stage_number := int(data.get("current_stage", 1)) if bool(data.get("has_data", false)) else 1
	var error := get_tree().change_scene_to_file(STAGE_PATHS[stage_number - 1])
	if error != OK:
		push_error("Não foi possível abrir a Fase %d: %s" % [stage_number, error_string(error)])
		SaveManager.clear_active_slot()


func _request_delete(slot_id: int) -> void:
	_pending_delete_slot = slot_id
	_delete_dialog.dialog_text = (
		"Apagar o progresso do Save %d? O ranking global será mantido." % slot_id
	)
	_delete_dialog.popup_centered(Vector2i(640, 190))


func _confirm_delete() -> void:
	if _pending_delete_slot == 0:
		return
	var error := SaveManager.delete_slot(_pending_delete_slot)
	if error != OK:
		push_error("Não foi possível apagar o save: %s" % error_string(error))
	_pending_delete_slot = 0
	_refresh_slots()


func _create_delete_dialog() -> void:
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "Apagar save"
	add_child(_delete_dialog)
	_delete_dialog.get_ok_button().text = "Apagar"
	_delete_dialog.get_cancel_button().text = "Cancelar"
	_delete_dialog.confirmed.connect(_confirm_delete)


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_PRINCIPAL)
