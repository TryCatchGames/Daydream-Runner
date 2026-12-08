extends HudFrame

@export var system: ScoreSystem
@export var pulse_tint := Color("#ffd098")
@export_range(0.05, 0.5, 0.01) var pulse_duration := 0.25
@export_range(12, 36) var maximum_font_size := 27

@onready var _normal_accent := accent
@onready var value_label: Label = $Contents/Value
@onready var _double_points: Label = $Contents/Heading/DoublePoints
var pulse: Tween
var previous_score: int = 0


func _ready() -> void:
	if system == null:
		return
	system.score_changed.connect(_update_score)
	system.points_awarded.connect(_show_obstacle_points)
	_update_score(system.get_score(), system.max_score)


func set_double_points(active: bool) -> void:
	if _double_points.visible == active:
		return
	_double_points.visible = active
	accent = Color("#f3c177") if active else _normal_accent


func _update_score(total: int, maximum: int) -> void:
	var digits := maxi(5, str(maximum).length())
	value_label.text = system.format_score()
	# Reduz a fonte para limites maiores sem cortar os algarismos.
	value_label.add_theme_font_size_override("font_size", mini(maximum_font_size, floori(190.0 / digits)))
	if total > previous_score:
		if pulse:
			pulse.kill()
		value_label.self_modulate = pulse_tint * Color(1.25, 1.25, 1.25, 1.0)
		pulse = create_tween()
		pulse.tween_property(value_label, "self_modulate", Color.WHITE, pulse_duration)
	previous_score = total


func _show_obstacle_points(source_id: StringName, amount: int, _total: int) -> void:
	if source_id != &"obstacle_cleared":
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var gain := Label.new()
	gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.text = "+%d" % amount
	gain.add_theme_font_override("font", value_label.get_theme_font("font"))
	gain.add_theme_font_size_override("font_size", 20 if amount >= 100 else 16)
	gain.add_theme_color_override("font_color", Color("#ffd98d") if amount >= 300 else Color("#fff0ce"))
	gain.add_theme_color_override("font_outline_color", Color("#242039"))
	gain.add_theme_constant_override("outline_size", 5)
	get_parent().add_child(gain)
	var origin := player.get_global_transform_with_canvas().origin
	var width := gain.get_combined_minimum_size().x
	gain.position = Vector2(
		clampf(origin.x - width / 2.0, 8.0, get_viewport_rect().size.x - width - 8.0),
		maxf(44.0, origin.y - 130.0)
	).round()
	var animation := gain.create_tween().set_parallel()
	animation.tween_property(gain, "position:y", gain.position.y - 32.0, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(gain, "modulate:a", 0.0, 0.25).set_delay(0.33)
	if amount >= 600:
		gain.pivot_offset = Vector2(width / 2.0, gain.size.y / 2.0)
		gain.scale = Vector2.ONE * 1.16
		animation.tween_property(gain, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.chain().tween_callback(gain.queue_free)
