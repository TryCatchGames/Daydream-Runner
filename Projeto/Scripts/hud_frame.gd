@tool
class_name HudFrame
extends MarginContainer
## Moldura compacta com a mesma geometria em degraus do contador de esquivas.

@export var accent := Color("#ab718b"):
	set(value):
		if accent == value:
			return
		accent = value
		queue_redraw()
@export var surface := Color("#1c152bef"):
	set(value):
		surface = value
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size.floor())
	if bounds.size.x < 22.0 or bounds.size.y < 16.0:
		return
	_stepped_rect(Rect2(Vector2(2, 3), bounds.size), Color("#090712b8"))
	_stepped_rect(bounds, accent.darkened(0.47))
	_stepped_rect(bounds.grow(-2), surface)
	draw_rect(Rect2(8, 3, bounds.size.x - 16, 1), Color("#4c3654"))
	draw_rect(Rect2(8, bounds.size.y - 4, bounds.size.x - 16, 1), Color("#3a2a46"))
	for x in [6.0, bounds.size.x - 13.0]:
		draw_rect(Rect2(x, 4, 7, 2), accent)
		draw_rect(Rect2(x, bounds.size.y - 6, 7, 2), accent.darkened(0.2))


func _stepped_rect(rect: Rect2, color: Color) -> void:
	var p := rect.position
	var r := rect.end
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(4, 0), Vector2(r.x - 4, p.y), Vector2(r.x - 4, p.y + 2),
		Vector2(r.x - 2, p.y + 2), Vector2(r.x - 2, p.y + 4), Vector2(r.x, p.y + 4),
		r - Vector2(0, 4), r - Vector2(2, 4), r - Vector2(2, 2), r - Vector2(4, 2),
		r - Vector2(4, 0), Vector2(p.x + 4, r.y), Vector2(p.x + 4, r.y - 2),
		Vector2(p.x + 2, r.y - 2), Vector2(p.x + 2, r.y - 4), Vector2(p.x, r.y - 4),
		p + Vector2(0, 4), p + Vector2(2, 4), p + Vector2(2, 2), p + Vector2(4, 2),
	]), color)
