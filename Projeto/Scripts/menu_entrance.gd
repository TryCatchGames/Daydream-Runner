class_name MenuEntrance
extends RefCounted


static func reveal(menu: Node, items: Array, duration := 0.22, interval := 0.04) -> Tween:
	var animation := menu.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	animation.set_ease(Tween.EASE_OUT)
	for index in items.size():
		var item := items[index] as CanvasItem
		item.modulate.a = 0.0
		animation.tween_property(item, "modulate:a", 1.0, duration).set_delay(index * interval)
	return animation
