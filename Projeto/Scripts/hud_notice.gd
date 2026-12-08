@tool
class_name HudNotice
extends CenterContainer

@export var text := "":
	set(value):
		text = value
		_refresh()
@export var icon: Texture2D:
	set(value):
		icon = value
		_refresh()
@export var accent := Color("#cab3d5"):
	set(value):
		accent = value
		_refresh()
@export var font_size := 12:
	set(value):
		font_size = value
		_refresh()
@export var suppressed_text := "":
	set(value):
		suppressed_text = value
		_refresh()
var _seconds := -1
var _flash: Tween

@onready var _frame: HudFrame = $Frame
@onready var _icon: TextureRect = $Frame/Row/Icon
@onready var _value: RichTextLabel = $Frame/Row/Value


func _ready() -> void:
	_refresh()


func report(message: String, seconds := -1) -> void:
	if text == message and _seconds == seconds:
		return
	var time_added := _seconds >= 0 and seconds > _seconds
	var message_changed := text != message and (seconds < 0 or _seconds < 0)
	_seconds = seconds
	text = message
	if not is_visible_in_tree() or not _frame.visible:
		return
	if time_added or message_changed:
		if _flash:
			_flash.kill()
		_frame.modulate = Color(1.15, 1.38, 1.25) if time_added else Color(1, 1, 1, 0.68)
		_flash = create_tween()
		_flash.tween_property(_frame, ^"modulate", Color.WHITE, 0.24)


func _refresh() -> void:
	if not is_node_ready():
		return
	_frame.visible = not text.is_empty() and text != suppressed_text
	_icon.texture = icon
	_icon.visible = icon != null
	var urgent := _seconds >= 0 and _seconds <= 5
	_frame.accent = Color("#f38696") if urgent else accent
	_value.add_theme_font_size_override(&"normal_font_size", font_size)
	_value.custom_minimum_size.x = ceilf(theme.default_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 2.0
	if _seconds >= 0:
		var time := "%02d:%02d" % [floori(_seconds / 60.0), _seconds % 60]
		var tint := "ff9da8" if urgent else "ffda91"
		_value.text = text.replace(time, "[color=#%s]%s[/color]" % [tint, time])
	else:
		_value.text = text
