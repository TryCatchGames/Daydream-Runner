extends HBoxContainer

@onready var _indicators: Array[Control] = [$Charge1, $Charge2, $Charge3, $Charge4]

var _player: Node


func _ready() -> void:
	hide()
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
	for index in range(mini(_indicators.size(), charge_progress.size())):
		_indicators[index].call("set_progress", charge_progress[index])
