@tool
class_name GlobalRankingCard
extends Control

@export_range(1, 99) var stage_number := 1:
	set(value):
		stage_number = value
		if is_node_ready():
			_apply_identity()
@export var stage_name := "Tutorial":
	set(value):
		stage_name = value
		if is_node_ready():
			_apply_identity()
@export var stage_icon: Texture2D:
	set(value):
		stage_icon = value
		if is_node_ready():
			_apply_identity()
@export var accent_color := Color("#f591a9"):
	set(value):
		accent_color = value
		if is_node_ready():
			_apply_identity()

@export_group("Hover")
@export_range(0.0, 0.5, 0.01) var hover_duration := 0.16
@export_range(0.0, 1.0, 0.05) var hover_strength := 0.8

var _hover_tween: Tween

@onready var surface: Control = $Surface
@onready var _highlight: NinePatchRect = %Highlight
@onready var _identity_light: ColorRect = %IdentityLight
@onready var _table: Control = %Table
@onready var _rows: VBoxContainer = %Rows
@onready var _empty: Control = %Empty
@onready var _engraving: TextureRect = %Engraving


func _ready() -> void:
	_apply_identity()
	if Engine.is_editor_hint():
		return
	mouse_entered.connect(_animate_hover.bind(true))
	mouse_exited.connect(_animate_hover.bind(false))


func set_entries(entries: Array) -> void:
	_empty.visible = entries.is_empty()
	_table.visible = not _empty.visible
	for index in _rows.get_child_count():
		var row := _rows.get_child(index) as GlobalRankingEntry
		var entry: Dictionary = entries[index] if index < entries.size() else {}
		row.present(index + 1, entry)


func _apply_identity() -> void:
	%StageIcon.texture = stage_icon
	%StageNumber.text = "FASE %02d" % stage_number
	%StageNumber.add_theme_color_override(&"font_color", accent_color)
	%StageName.text = stage_name.to_upper()
	%IdentityMark.self_modulate = accent_color
	_highlight.self_modulate = Color(accent_color, _highlight.self_modulate.a)
	_identity_light.color = Color(accent_color, 0.07)
	_engraving.self_modulate = Color(Color("#a888b0").lerp(accent_color, 0.34), 0.8)


func _animate_hover(active: bool) -> void:
	if _hover_tween:
		_hover_tween.kill()
	var strength := hover_strength if active else 0.0
	_hover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_hover_tween.tween_property(_highlight, "self_modulate:a", strength, hover_duration)
	_hover_tween.tween_property(_identity_light, "self_modulate:a", strength, hover_duration)
