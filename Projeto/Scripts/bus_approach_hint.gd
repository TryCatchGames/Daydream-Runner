extends CanvasLayer
## Sinaliza o ônibus fora da tela a quem está perto da borda de entrada.

@export var texture: Texture2D

@onready var _sprite: AnimatedSprite2D = $"../AnimatedSprite2D"
@onready var _marker: Node2D = $Marker
@onready var _player := get_tree().get_first_node_in_group("player") as Node2D
@onready var _conveyor := get_tree().get_first_node_in_group("esteira")


func _ready() -> void:
	_marker.draw.connect(_draw_marker)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_conveyor):
		_marker.hide()
		return
	var left := _sprite.offset.x - (texture.get_width() * 0.5 if _sprite.centered else 0.0)
	var front := _sprite.get_global_transform_with_canvas() * Vector2(left, _sprite.offset.y)
	var player_x := _player.get_global_transform_with_canvas().origin.x
	var right := get_viewport().get_visible_rect().size.x
	_marker.visible = (
		_conveyor.call("get_scroll_speed") > 0.0
		and player_x > right - 370.0 and front.x > right
		and front.x - player_x < 640.0
	)
	_marker.position = Vector2(right - 124.0, front.y - 98.0).round()


func _draw_marker() -> void:
	_marker.draw_style_box(_marker_background(), Rect2(0, 0, 78, 28))
	_marker.draw_texture_rect(texture, Rect2(5, 6, 55, 16), false)
	_marker.draw_colored_polygon(PackedVector2Array([Vector2(71, 8), Vector2(63, 14), Vector2(71, 20)]), Color("#faf1d2"))


func _marker_background() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181f37e8")
	style.border_color = Color("#bac6d9")
	style.set_border_width_all(2)
	return style
