@tool
extends ArcadeButton

@export var caption := "CRÉDITOS":
	set(value):
		caption = value
		if is_node_ready():
			_update_art()
@export var description := "":
	set(value):
		description = value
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
	$Art/Caption.text = caption
	$Art/Description.text = description
	$Art/Emblem.texture = emblem
	accessibility_name = caption.replace("\n", " ")
