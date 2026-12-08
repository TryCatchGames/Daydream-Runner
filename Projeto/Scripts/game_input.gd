extends Node

signal input_device_changed
signal menu_input_changed(mode: MenuInput)

enum MenuInput { MOUSE, KEYBOARD, JOYPAD }

const STICK_DEADZONE := 0.25
const FAST_FALL_DEADZONE := 0.65
const NO_JOYPAD := -1

var _active_joypad := NO_JOYPAD
var _shuriken_joypad := NO_JOYPAD
var _confirming_joypad := NO_JOYPAD
var _block_presses_through_frame := -1
var menu_input := MenuInput.MOUSE
var _pointer_travel := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputMap.action_set_deadzone(&"mover_frente", STICK_DEADZONE)
	InputMap.action_set_deadzone(&"mover_tras", STICK_DEADZONE)
	InputMap.action_set_deadzone(&"mover_baixo", FAST_FALL_DEADZONE)
	InputMap.action_set_deadzone(&"shuriken", STICK_DEADZONE)

	# Os nomes das ações horizontais são legados. A/← é o lado esquerdo.
	_add_axis(&"mover_frente", JOY_AXIS_LEFT_X, -1.0)
	_add_axis(&"mover_tras", JOY_AXIS_LEFT_X, 1.0)
	_add_axis(&"mover_baixo", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis(&"shuriken", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_button(&"mover_frente", JOY_BUTTON_DPAD_LEFT)
	_add_button(&"mover_tras", JOY_BUTTON_DPAD_RIGHT)
	_add_button(&"mover_baixo", JOY_BUTTON_DPAD_DOWN)
	_add_button(&"pular", JOY_BUTTON_A)
	_add_button(&"attack", JOY_BUTTON_X)
	_add_button(&"dash", JOY_BUTTON_RIGHT_SHOULDER)
	_add_button(&"ui_accept", JOY_BUTTON_A)
	_add_button(&"ui_cancel", JOY_BUTTON_B)
	InputMap.add_action(&"pausar")
	_add_button(&"pausar", JOY_BUTTON_START)

	var connected := Input.get_connected_joypads()
	if not connected.is_empty():
		_set_active_joypad(connected[0])
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# Observa o evento antes que uma interface o consuma.
	get_tree().root.window_input.connect(_on_window_input)


func using_gamepad() -> bool:
	return _active_joypad != NO_JOYPAD


func horizontal_direction() -> float:
	var right := Input.is_action_pressed(&"mover_tras")
	var left := Input.is_action_pressed(&"mover_frente")
	return float(right) - float(left)


func gameplay_just_pressed(action: StringName) -> bool:
	return accepts_gameplay_presses() and Input.is_action_just_pressed(action)


func accepts_gameplay_presses() -> bool:
	return Engine.get_physics_frames() > _block_presses_through_frame



func discard_pending_gameplay_presses() -> void:
	# Um just_pressed da interface ou do dispositivo removido pode durar até o próximo tick.
	_block_presses_through_frame = Engine.get_physics_frames() + 1


func shuriken_gamepad_direction(facing: Vector2) -> Vector2:
	if _shuriken_joypad == NO_JOYPAD:
		return Vector2.ZERO
	var stick := _right_stick(_shuriken_joypad)
	return stick.normalized() if stick.length_squared() >= STICK_DEADZONE ** 2 else facing


func _on_window_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed_by_event(&"shuriken", event):
		_shuriken_joypad = event.device if event is InputEventJoypadMotion else NO_JOYPAD

	if event is InputEventJoypadButton:
		if event.is_action(&"ui_accept"):
			if event.pressed:
				_confirming_joypad = event.device
			elif _confirming_joypad == event.device:
				_confirming_joypad = NO_JOYPAD
		if event.pressed:
			_set_active_joypad(event.device)
	elif event is InputEventJoypadMotion:
		if _is_deliberate_motion(event):
			_set_active_joypad(event.device)
	elif event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			_set_active_joypad(NO_JOYPAD)
	elif event is InputEventMouseMotion and event.screen_relative.length_squared() >= 4.0:
		_set_active_joypad(NO_JOYPAD)


func _input(event: InputEvent) -> void:
	observe_menu_input(event)


func observe_menu_input(event: InputEvent) -> void:
	var mode := menu_input
	if event is InputEventMouseMotion:
		var movement: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
		_pointer_travel += movement
		if _pointer_travel.length_squared() >= 4.0:
			mode = MenuInput.MOUSE
			_pointer_travel = Vector2.ZERO
	elif event is InputEventMouseButton and event.pressed:
		mode = MenuInput.MOUSE
	elif event is InputEventKey and event.pressed:
		if _is_menu_action(event):
			mode = MenuInput.KEYBOARD
	elif event is InputEventJoypadButton and event.pressed:
		if _is_menu_action(event):
			mode = MenuInput.JOYPAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= 0.55:
		if _is_menu_action(event):
			mode = MenuInput.JOYPAD
	if mode != menu_input:
		menu_input = mode
		_pointer_travel = Vector2.ZERO
		menu_input_changed.emit(mode)


func _is_menu_action(event: InputEvent) -> bool:
	return (
		event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down")
		or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")
		or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")
		or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")
		or event.is_action_pressed(&"pausar")
	)


func _is_deliberate_motion(event: InputEventJoypadMotion) -> bool:
	match event.axis:
		JOY_AXIS_LEFT_X:
			return absf(event.axis_value) >= STICK_DEADZONE
		JOY_AXIS_LEFT_Y:
			return event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down")
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			return _right_stick(event.device).length_squared() >= STICK_DEADZONE ** 2
		JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
			return event.axis_value >= STICK_DEADZONE
	return false


func _right_stick(device: int) -> Vector2:
	return Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))


func _set_active_joypad(device: int) -> void:
	var was_gamepad := using_gamepad()
	_active_joypad = device
	if was_gamepad != using_gamepad():
		input_device_changed.emit()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	# A Godot limpa os botões/eixos do dispositivo. O foco também precisa
	# cancelar uma confirmação que estava esperando o evento de soltura.
	if _confirming_joypad == device:
		_confirming_joypad = NO_JOYPAD
		var focused := get_viewport().gui_get_focus_owner() as BaseButton
		if focused != null and not Input.is_action_pressed(&"ui_accept") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			focused.release_focus()
			focused.grab_focus()
	if _shuriken_joypad == device:
		_shuriken_joypad = NO_JOYPAD
	if _active_joypad == device:
		discard_pending_gameplay_presses()
		_set_active_joypad(NO_JOYPAD)


func _add_button(action: StringName, index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = index
	InputMap.action_add_event(action, event)


func _add_axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)
