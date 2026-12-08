class_name ArcadeDialog
extends Control

signal accepted
signal dismissed

@export var two_actions := false
@export var safe_caption := "OK"

var _entrance: Tween

@onready var _message: Label = %Message
@onready var _safe: Button = %OK
@onready var _confirm: Button = %Confirm


func _ready() -> void:
	_safe.text = safe_caption
	_confirm.visible = two_actions
	_safe.pressed.connect(dismissed.emit)
	_confirm.pressed.connect(accepted.emit)


func present(message: String) -> void:
	_message.text = message
	show()
	_safe.grab_focus()
	if _entrance:
		_entrance.kill()
	_entrance = MenuEntrance.reveal(self, [%DialogBody], 0.16)
