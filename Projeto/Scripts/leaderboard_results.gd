extends CanvasLayer

signal replay_requested
signal continue_requested

const GameInputService := preload("res://Scripts/game_input.gd")
const Leaderboard := preload("res://Scripts/leaderboard.gd")
const INITIALS_LENGTH := 3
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
var _letter_index := 0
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
	_run = run
	_leaving = false
	_letter_index = 0
	_register_failed = false
	_continue.visible = can_continue
	%Phase.text = "FASE %02d  /  %s" % [phase_number, phase_name.to_upper()]
	%ScoreReveal.present(run.score, run.victory)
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
	_save.disabled = _entry.text.length() != INITIALS_LENGTH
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
		initials.text = _run.entries[index].initials if filled and not _run.entries[index].initials.is_empty() else "---"
		points.text = "%05d" % _run.entries[index].score if filled else "-----"


func _on_initials_changed(value: String) -> void:
	var caret := _entry.caret_column
	var filtered := Leaderboard.LeaderboardRules.filter_initials(value).left(INITIALS_LENGTH)
	if value != filtered:
		_entry.text = filtered
		_entry.caret_column = mini(filtered.length(), Leaderboard.LeaderboardRules.filter_initials(value.left(caret)).length())
	_save.disabled = filtered.length() != INITIALS_LENGTH


func _input(event: InputEvent) -> void:
	if _run == null or _leaving or not _entry.is_visible_in_tree():
		return
	if event is InputEventJoypadButton and event.is_action_pressed(&"ui_cancel"):
		if _entry.has_focus() and _letter_index > 0:
			_letter_index -= 1
			_highlight_letter()
		elif _entry.has_focus() or _save.has_focus():
			_letter_index = 0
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
	_entry.text = _entry.text.rpad(INITIALS_LENGTH, "A")
	_save.disabled = false
	match action:
		&"ui_left":
			_letter_index = maxi(_letter_index - 1, 0)
		&"ui_right":
			_letter_index = mini(_letter_index + 1, INITIALS_LENGTH - 1)
		&"ui_up", &"ui_down":
			var step := 1 if action == &"ui_up" else -1
			var letter := String.chr(65 + posmod(_entry.text.unicode_at(_letter_index) - 65 + step, 26))
			_entry.text = _entry.text.left(_letter_index) + letter + _entry.text.substr(_letter_index + 1)
		&"ui_accept":
			if _letter_index == INITIALS_LENGTH - 1:
				_register()
			else:
				_letter_index += 1
	_highlight_letter()
	_update_entry_hint()


func _highlight_letter() -> void:
	if _entry.has_focus() and _entry.text.length() == INITIALS_LENGTH:
		_entry.caret_column = _letter_index + 1
		_entry.select(_letter_index, _letter_index + 1)


func _on_entry_focused() -> void:
	if _game_input.using_gamepad():
		_highlight_letter()


func _update_entry_hint() -> void:
	if _run != null and _entry.is_visible_in_tree() and not _register_failed:
		_show_entry_hint()


func _show_entry_hint() -> void:
	var hint := "Digite 3 letras A-Z para identificar seu recorde."
	if _game_input.using_gamepad():
		var confirm := "salvar" if _letter_index == INITIALS_LENGTH - 1 else "avançar"
		hint = "←/→: posição   ↑/↓: letra\nA/Cruz: %s   B/Círculo: voltar" % confirm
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
