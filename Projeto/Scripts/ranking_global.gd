extends Control

const EXTRAS := "res://Scenes/Menus/extras.tscn"

@export_group("Entrada")
@export_range(0.0, 0.6, 0.01) var entry_duration := 0.26
@export_range(0.0, 0.15, 0.01) var card_stagger := 0.05
@export_range(0, 20) var entry_offset := 10

@onready var _header: Control = %Marquee
@onready var _back: Button = %Voltar
@onready var _sparkle: Control = %Sparkle
@onready var _cards: Array[GlobalRankingCard] = [%Fase1, %Fase2, %Fase3, %Fase4, %Fase5]


func _ready() -> void:
	var stage_rankings := {}
	for card in _cards:
		stage_rankings[card.stage_number] = SaveManager.get_ranking(card.stage_number)
	set_rankings(stage_rankings)

	_back.pressed.connect(_return_to_extras)
	_back.grab_focus()
	_animate_entrance()
	_animate_sparkle()


func set_rankings(stage_rankings: Dictionary) -> void:
	for card in _cards:
		card.set_entries(stage_rankings.get(card.stage_number, []))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_extras()


func _animate_entrance() -> void:
	if is_zero_approx(entry_duration):
		return
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reveal(tween, _header, 0.0, -entry_offset)
	for index in _cards.size():
		_reveal(tween, _cards[index].surface, index * card_stagger, entry_offset)


func _reveal(tween: Tween, control: Control, delay: float, offset: int) -> void:
	var rest_y := control.position.y
	control.position.y += offset
	control.modulate.a = 0.0
	tween.tween_property(control, "position:y", rest_y, entry_duration).set_delay(delay)
	tween.tween_property(control, "modulate:a", 1.0, entry_duration).set_delay(delay)


func _animate_sparkle() -> void:
	var tween := create_tween().set_loops()
	tween.tween_interval(2.4)
	tween.tween_property(_sparkle, "self_modulate:a", 1.0, 0.11)
	tween.tween_property(_sparkle, "self_modulate:a", 0.0, 0.28)


func _return_to_extras() -> void:
	get_tree().change_scene_to_file(EXTRAS)
