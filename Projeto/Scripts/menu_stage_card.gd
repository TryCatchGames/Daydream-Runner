@tool
extends ArcadeButton

@export_range(1, 5) var stage_number := 1:
	set(value):
		stage_number = value
		if is_node_ready():
			_update_art()
@export_multiline var stage_caption := "TUTORIAL":
	set(value):
		stage_caption = value
		if is_node_ready():
			_update_art()
@export var preview: Texture2D:
	set(value):
		preview = value
		if is_node_ready():
			_update_art()
@export var emblem: Texture2D:
	set(value):
		emblem = value
		if is_node_ready():
			_update_art()


func _ready() -> void:
	_update_art()
	super._ready()


func _update_art() -> void:
	$Art/Number.text = "FASE %02d" % stage_number
	$Art/Caption.text = stage_caption
	$Art/Preview.texture = preview
	$Art/Emblem.texture = emblem
	accessibility_name = "Fase %d, %s" % [stage_number, stage_caption.replace("\n", " ")]


func _update_colors() -> void:
	super._update_colors()
	$Art/Number.modulate = accent_color
