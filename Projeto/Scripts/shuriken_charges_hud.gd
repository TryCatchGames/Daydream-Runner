extends HudFrame

@onready var _indicators: Array[Control] = [$Row/Charge1, $Row/Charge2, $Row/Charge3, $Row/Charge4]

var _player: Node
var _last_progress := PackedFloat32Array()
var _pulses: Dictionary[int, Tween] = {}
var _charge_marks: Array[ColorRect] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	hide()
	for indicator in _indicators:
		var mark := ColorRect.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(5, 27)
		mark.size = Vector2(18, 2)
		indicator.add_child(mark)
		_charge_marks.append(mark)
	call_deferred("_connect_to_player")


func _exit_tree() -> void:
	if is_instance_valid(_player) and _player.has_signal("shuriken_state_changed"):
		if _player.is_connected("shuriken_state_changed", _on_shuriken_state_changed):
			_player.disconnect("shuriken_state_changed", _on_shuriken_state_changed)
	_player = null


func _connect_to_player() -> void:
	if not is_inside_tree() or is_instance_valid(_player):
		return
	var candidate := get_tree().get_first_node_in_group("player")
	if candidate == null or not candidate.has_signal("shuriken_state_changed"):
		return
	_player = candidate
	_player.connect("shuriken_state_changed", _on_shuriken_state_changed)
	if _player.has_method("get_shuriken_indicator_state"):
		var state: Dictionary = _player.call("get_shuriken_indicator_state")
		_on_shuriken_state_changed(
			bool(state.get("unlocked", false)),
			state.get("charge_progress", PackedFloat32Array())
		)


func _on_shuriken_state_changed(unlocked: bool, charge_progress: PackedFloat32Array) -> void:
	visible = unlocked
	if not unlocked:
		return
	for index in _indicators.size():
		var progress := charge_progress[index] if index < charge_progress.size() else 0.0
		var indicator := _indicators[index]
		indicator.call("set_progress", progress)
		var is_charged := progress >= 1.0
		_charge_marks[index].color = Color("#9be6dc") if is_charged else Color("#554965")
		if index >= _last_progress.size():
			continue
		var was_ready := _last_progress[index] >= 1.0
		if was_ready != is_charged:
			if _pulses.has(index):
				_pulses[index].kill()
			indicator.modulate = Color(1.4, 1.6, 1.7) if is_charged else Color(0.64, 0.69, 0.85)
			var pulse := indicator.create_tween()
			pulse.tween_property(indicator, ^"modulate", Color.WHITE, 0.22)
			_pulses[index] = pulse
	_last_progress = charge_progress.duplicate()
