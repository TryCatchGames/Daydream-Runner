extends Control

@export_range(0.1, 20.0, 0.1, "suffix:s") var animation_duration: float = 3.0

@onready var _indicator := $Center/Column/ShurikenIndicator
@onready var _checkpoints: HBoxContainer = $Center/Column/Checkpoints


func _ready() -> void:
	for index in _checkpoints.get_child_count():
		var button := _checkpoints.get_child(index) as Button
		button.pressed.connect(_indicator.set_progress.bind(index / 4.0))
	$Center/Column/Play.pressed.connect(_play)


func _play() -> void:
	_indicator.set_progress(0.0)
	_indicator.animate_progress(1.0, animation_duration)
