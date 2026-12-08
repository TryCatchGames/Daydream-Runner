extends CanvasLayer

signal replay_requested
signal continue_requested

const GameInputService := preload("res://Scripts/game_input.gd")
const Leaderboard := preload("res://Scripts/leaderboard.gd")
const Nickname := preload("res://Scripts/leaderboard_nickname.gd")
const ARCADE_ACTIONS: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept"]

@export_group("Tabela")
@export var row_style: StyleBox
@export var alternate_row_style: StyleBox
@export var first_row_style: StyleBox
@export var current_row_style: StyleBox
@export var gold := Color("#ffd36e")
@export var current_color := Color("#8df5d5")
@export var empty_color := Color("#a69bb7")

@onready var _game_input: GameInputService = get_node("/root/GameInput")
@onready var _entry: LineEdit = %Initials
@onready var _save: Button = %Save
@onready var _replay: Button = %Replay
@onready var _continue: Button = %Continue
@onready var _record: Label = %Record
@onready var _status: Label = %Status

var _run: Leaderboard.Run
var _leaving := false
var _character_index := 0
var _register_failed := false


func _ready() -> void:
	_entry.text_changed.connect(_on_initials_changed)
	_entry.text_submitted.connect(func(_value: String) -> void: _register())
	_entry.focus_entered.connect(_on_entry_focused)
	_save.pressed.connect(_register)
	_replay.pressed.connect(_leave.bind(replay_requested))
	_continue.pressed.connect(_leave.bind(continue_requested))
	_game_input.input_device_changed.connect(_update_entry_hint)


func present(run: Leaderboard.Run, phase_number: int, phase_name: String, can_continue: bool) -> void:
	var music := get_tree().get_first_node_in_group(&"campaign_music") as AudioStreamPlayer
	if is_instance_valid(music) and music.playing:
		var fade := music.create_tween()
		fade.tween_property(music, "volume_linear", 0.0, 0.18)
		fade.tween_callback(music.stop)

	_run = run
	_leaving = false
	_character_index = 0
	_register_failed = false
	_continue.visible = can_continue
	%Phase.text = "FASE %02d  /  %s" % [phase_number, phase_name.to_upper()]
	%ScoreReveal.present(run.score, run.victory)
	%BestCombo.visible = run.victory != null and run.victory.best_combo > 0
	if %BestCombo.visible:
		var best := run.victory.best_combo
		%BestComboValue.text = "%d %s" % [best, "ESQUIVA" if best == 1 else "ESQUIVAS"]
		%BestComboValue.add_theme_color_override("font_color", gold if run.victory.reached_max_combo_tier else current_color)
	_entry.clear()
	_refresh()
	if _entry.is_visible_in_tree():
		_entry.grab_focus()
	else:
		_replay.grab_focus()

	var entrance := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var sections: Array[Control] = [%Header, %Summary, %Board, %Actions]
	for index in sections.size():
		var section := sections[index]
		section.modulate.a = 0.0
		entrance.tween_property(section, "modulate:a", 1.0, 0.28).set_delay(index * 0.065)
	if _record.visible:
		var pulse := create_tween()
		pulse.tween_interval(0.35)
		pulse.tween_property(_record, "modulate", Color("#ffe6b7"), 0.30).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(_record, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)


func _refresh() -> void:
	var qualified := _run.position > 0
	%Entry.visible = qualified and not _run.saved
	_save.disabled = _run.saved or not Nickname.is_valid(_entry.text)
	_record.visible = _run.is_record
	if qualified:
		%Position.text = "%dº LUGAR NO TOP 5" % _run.position
	elif _run.load_error == OK:
		%Position.text = "FORA DO TOP 5"
	else:
		%Position.text = "RANKING INDISPONÍVEL"

	if _run.saved:
		_status.text = "Resultado salvo!"
	elif qualified:
		_show_entry_hint()
	elif _run.load_error != OK:
		_status.text = "Arquivo de recordes com problemas."
	else:
		_status.text = "Sua pontuação não superou\nos recordes atuais."

	for index in Leaderboard.LIMIT:
		var row := %Rows.get_child(index) as PanelContainer
		var place := row.get_node("Columns/Place") as Label
		var initials := row.get_node("Columns/Initials") as Label
		var points := row.get_node("Columns/Points") as Label
		var filled := index < _run.entries.size()
		var current := _run.saved and index + 1 == _run.position
		var style := row_style if index % 2 == 0 else alternate_row_style
		if current:
			style = current_row_style
		elif index == 0 and filled:
			style = first_row_style
		row.add_theme_stylebox_override("panel", style)
		var place_color := gold if index == 0 and filled else empty_color
		if current and index > 0:
			place_color = current_color
		place.add_theme_color_override("font_color", place_color)
		initials.add_theme_color_override("font_color", current_color if current else Color.WHITE if filled else empty_color)
		points.add_theme_color_override("font_color", gold if filled else empty_color)
		initials.text = _run.entries[index].initials if filled else "---"
		points.text = "%05d" % _run.entries[index].score if filled else "-----"


func _on_initials_changed(value: String) -> void:
	var caret := _entry.caret_column
	var filtered := Nickname.filter(value).left(Nickname.LENGTH)
	if value != filtered:
		_entry.text = filtered
		_entry.caret_column = mini(filtered.length(), Nickname.filter(value.left(caret)).length())
	_character_index = mini(_character_index, filtered.length())
	_save.disabled = not Nickname.is_valid(filtered)


func _input(event: InputEvent) -> void:
	if _run == null or _leaving or not _entry.is_visible_in_tree():
		return
	if event is InputEventJoypadButton and event.is_action_pressed(&"ui_cancel"):
		if _entry.has_focus() and _character_index > 0:
			_character_index -= 1
			_highlight_character()
		elif _entry.has_focus() or _save.has_focus():
			_character_index = 0
			var next_button := _continue if _continue.visible else _replay
			next_button.grab_focus()
		else:
			return
		get_viewport().set_input_as_handled()
		_update_entry_hint()
		return
	if not _entry.has_focus() or not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	for action in ARCADE_ACTIONS:
		if Input.is_action_just_pressed_by_event(action, event):
			get_viewport().set_input_as_handled()
			_edit_with_gamepad(action)
			break


func _edit_with_gamepad(action: StringName) -> void:
	var last_position := Nickname.LENGTH - 1
	var next_position := mini(_entry.text.length(), last_position)
	match action:
		&"ui_left":
			_character_index = maxi(_character_index - 1, 0)
		&"ui_right":
			_character_index = mini(_character_index + 1, next_position)
		&"ui_up", &"ui_down":
			var characters := Nickname.CHARACTERS
			var step := 1 if action == &"ui_up" else -1
			var index := -1 if step == 1 else 0
			if _character_index < _entry.text.length():
				index = characters.find(_entry.text[_character_index])
			var character := characters[posmod(index + step, characters.length())]
			_entry.text = _entry.text.left(_character_index) + character + _entry.text.substr(_character_index + 1)
			_save.disabled = not Nickname.is_valid(_entry.text)
		&"ui_accept":
			if _character_index == last_position:
				_register()
			else:
				_character_index = mini(_character_index + 1, next_position)
	_highlight_character()
	_update_entry_hint()


func _highlight_character() -> void:
	if not _entry.has_focus():
		return
	if _character_index < _entry.text.length():
		_entry.caret_column = _character_index + 1
		_entry.select(_character_index, _character_index + 1)
	else:
		_entry.deselect()
		_entry.caret_column = _character_index


func _on_entry_focused() -> void:
	if _game_input.using_gamepad():
		_highlight_character()


func _update_entry_hint() -> void:
	if _run != null and _entry.is_visible_in_tree() and not _register_failed:
		_show_entry_hint()


func _show_entry_hint() -> void:
	var hint := "Digite 3 caracteres (A–Z, 0–9) para salvar."
	if _game_input.using_gamepad():
		hint = "←/→: posição   ↑/↓: A–Z, 0–9"
		if _character_index < _entry.text.length():
			var confirm := "salvar" if _character_index == Nickname.LENGTH - 1 else "avançar"
			hint += "\nA/Cruz: %s   B/Círculo: voltar" % confirm
		else:
			hint += "\nB/Círculo: voltar"
	var prefix := "Arquivo de recordes com problemas.\n" if _run.load_error != OK else ""
	_status.text = prefix + hint


func _register() -> void:
	if _leaving or _run == null or not %Entry.visible or _save.disabled:
		return
	var error := _run.register(_entry.text)
	_register_failed = false
	_refresh()
	if error == OK:
		_replay.grab_focus()
	elif error == ERR_UNAVAILABLE and _run.load_error == OK and _run.position == 0:
		_replay.grab_focus()
	else:
		_register_failed = true
		_status.text = "Não foi possível salvar.\nVocê pode seguir ou tentar de novo."


func _leave(action: Signal) -> void:
	if _leaving:
		return
	_leaving = true
	action.emit()
