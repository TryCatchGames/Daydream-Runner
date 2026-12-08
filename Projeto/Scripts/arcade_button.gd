@tool
class_name ArcadeButton
extends Button

const InputService := preload("res://Scripts/game_input.gd")

@export var accent_color := Color("#eab0a9"):
	set(value):
		accent_color = value
		if is_node_ready():
			_update_colors()
@export_range(0.0, 1.0, 0.05) var hover_strength := 0.9
@export_range(0.0, 0.4, 0.01) var hover_duration := 0.13
@export_range(0.0, 4.0, 0.25) var wobble_amplitude := 1.0
@export_range(0.5, 8.0, 0.1) var wobble_speed := 3.0
@export var animated_detail: NodePath
@export var show_ornament := true:
	set(value):
		show_ornament = value
		if is_node_ready():
			_ornament.visible = value and not _marker.visible

var _interaction: Tween
var _phase: float
var _art_rest: Vector2
var _art: Control
var _input: InputService

@onready var _edge: NinePatchRect = $Feedback/Edge
@onready var _wash: ColorRect = $Feedback/Wash
@onready var _marker: TextureRect = $Feedback/Marker
@onready var _ornament: TextureRect = $Feedback/Ornament


func _enter_tree() -> void:
	# A primeira entrada aguarda _ready. Uma instância reinserida pode retomar seu detalhe.
	set_process(not Engine.is_editor_hint() and is_instance_valid(_art) and wobble_amplitude > 0.0)


func _ready() -> void:
	_update_colors()
	if Engine.is_editor_hint():
		return

	_input = get_node("/root/GameInput") as InputService
	_input.menu_input_changed.connect(_on_mode_changed)
	mouse_entered.connect(_sync_feedback)
	mouse_exited.connect(_sync_feedback)
	focus_entered.connect(_sync_feedback)
	focus_exited.connect(_sync_feedback)
	button_down.connect(_sync_feedback)
	button_up.connect(_sync_feedback)
	visibility_changed.connect(_sync_feedback)
	_phase = randf_range(0.0, TAU)
	_art = get_node_or_null(animated_detail) as Control if not animated_detail.is_empty() else _ornament
	if _art:
		_art_rest = _art.position
		# O ornamento tem âncora na borda. A animação usa seus offsets locais.
		if _art == _ornament:
			_art_rest = Vector2(_ornament.offset_left, _ornament.offset_top)
	set_process(is_instance_valid(_art) and wobble_amplitude > 0.0)
	_sync_feedback()


func _exit_tree() -> void:
	set_process(false)
	if _interaction:
		_interaction.kill()


func _process(delta: float) -> void:
	# O recarregamento do script no editor pode preservar instâncias já abertas.
	if Engine.is_editor_hint() or not is_instance_valid(_art) or not is_ancestor_of(_art):
		set_process(false)
		return

	_phase = fmod(_phase + delta * wobble_speed, TAU)
	var step := roundf(sin(_phase) * wobble_amplitude)
	if _art == _ornament:
		var height := _ornament.size.y
		_ornament.offset_top = _art_rest.y + step
		_ornament.offset_bottom = _ornament.offset_top + height
	else:
		_art.position.y = _art_rest.y + step


func _update_colors() -> void:
	_ornament.self_modulate = Color(accent_color, 0.72)
	_ornament.visible = show_ornament and not _marker.visible
	_wash.color = Color(accent_color, 0.12)


func _on_mode_changed(_mode: InputService.MenuInput) -> void:
	_sync_feedback()


func _sync_feedback() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return

	var selecting := _input.menu_input != InputService.MenuInput.MOUSE
	var focused := not disabled and selecting and has_focus() and is_visible_in_tree()
	var hovered := not disabled and not selecting and is_hovered()
	var pressed_now := not disabled and get_draw_mode() == BaseButton.DRAW_PRESSED
	var accent := Color("#98f2d5") if focused else accent_color
	var weight := hover_strength if hovered or focused else 0.0
	if pressed_now:
		weight = 1.0

	_edge.self_modulate = Color(accent, _edge.self_modulate.a)
	_wash.color = Color(accent, 0.19 if pressed_now else 0.10)
	_marker.visible = focused
	_ornament.visible = show_ornament and not focused
	if _interaction:
		_interaction.kill()
	_interaction = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_interaction.tween_property(_edge, "self_modulate:a", weight, hover_duration)
	_interaction.tween_property(_wash, "self_modulate:a", weight, hover_duration)
