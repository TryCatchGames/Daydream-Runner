extends Control

@onready var _slots: HBoxContainer = $CenterContainer/Slots
@onready var _back: Button = $Voltar
@onready var _dialog: ArcadeDialog = $DeleteDialog

var _pending_delete_slot := 0


func _ready() -> void:
	var cards := _slots.get_children()
	for card: SaveMenuCard in cards:
		card.primary.pressed.connect(_select_slot.bind(card.slot_number))
		card.erase.pressed.connect(_request_delete.bind(card.slot_number))
	_back.pressed.connect(_return_to_menu)
	_dialog.accepted.connect(_confirm_delete)
	_dialog.dismissed.connect(_cancel_delete)
	_refresh_slots()
	(cards[0] as SaveMenuCard).primary.grab_focus()
	MenuEntrance.reveal(self, [$Header] + cards + [_back])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _dialog.visible:
			_cancel_delete()
		else:
			_return_to_menu()


func _refresh_slots() -> void:
	var cards := _slots.get_children()
	for index in cards.size():
		var card := cards[index] as SaveMenuCard
		card.present(SaveManager.get_slot_data(card.slot_number))
		card.primary.focus_neighbor_bottom = card.primary.get_path_to(card.erase if card.erase.visible else _back)
		card.erase.focus_neighbor_bottom = card.erase.get_path_to(_back)
		for direction: int in [-1, 1]:
			var neighbor_index := index + direction
			if neighbor_index < 0 or neighbor_index >= cards.size():
				continue
			var neighbor := cards[neighbor_index] as SaveMenuCard
			var side := &"focus_neighbor_left" if direction < 0 else &"focus_neighbor_right"
			card.primary.set(side, card.primary.get_path_to(neighbor.primary))
			card.erase.set(side, card.erase.get_path_to(neighbor.primary))
	_back.focus_neighbor_top = _back.get_path_to((cards[1] as SaveMenuCard).primary)


func _select_slot(slot_id: int) -> void:
	if _dialog.visible or not SaveManager.select_slot(slot_id):
		return
	var data := SaveManager.get_slot_data(slot_id)
	var stage := int(data.get("current_stage", 1))
	var error := get_tree().change_scene_to_file("res://Scenes/Fases/Level_%d.tscn" % stage)
	if error != OK:
		push_error("Não foi possível abrir a Fase %d: %s" % [stage, error_string(error)])
		SaveManager.clear_active_slot()


func _request_delete(slot_id: int) -> void:
	if _dialog.visible:
		return
	_pending_delete_slot = slot_id
	_set_background_focus(false)
	_dialog.present(
		"Apagar o progresso do Save %02d?\n\nEsta ação é irreversível. O ranking global será mantido." % slot_id
	)


func _confirm_delete() -> void:
	if _pending_delete_slot == 0:
		return
	var error := SaveManager.delete_slot(_pending_delete_slot)
	if error != OK:
		push_error("Não foi possível apagar o save: %s" % error_string(error))
		_dialog.present("O Save %02d não pôde ser apagado." % _pending_delete_slot)
		return
	_refresh_slots()
	_cancel_delete()


func _cancel_delete() -> void:
	if _pending_delete_slot == 0:
		return
	var card := _slots.get_child(_pending_delete_slot - 1) as SaveMenuCard
	_pending_delete_slot = 0
	_dialog.hide()
	_set_background_focus(true)
	var target := card.erase if card.erase.visible else card.primary
	target.grab_focus()


func _set_background_focus(enabled: bool) -> void:
	var behavior := Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
	_slots.focus_behavior_recursive = behavior
	_back.focus_behavior_recursive = behavior


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://Scenes/Menus/menu_principal.tscn")
