extends CanvasLayer
class_name LeftScreenExitWatchdog

const HUD_FONT := preload("res://Sprites/Fonts/PressStart2P-Regular.ttf")
const ALERT_RED := Color("#f33d50")
const PANEL_COLOR := Color("#111720")
const TEXT_COLOR := Color("#f3e9db")

@export_node_path("Node2D") var player_path: NodePath = NodePath("../Player")
@export_range(1.0, 30.0, 0.5, "suffix:s") var return_time_seconds := 5.0
@export_range(0.0, 60.0, 1.0, "suffix:px") var screen_edge_margin := 34.0

var _player: Node2D
var _overlay: Control
var _indicator: Control
var _timer_label: Label
var _progress_bar: ProgressBar
var _counting_down := false
var _death_requested := false
var _remaining_seconds := 5.0


func _ready() -> void:
	layer = 20
	_player = get_node_or_null(player_path) as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		push_warning("LeftScreenExitWatchdog: jogador não encontrado.")
		set_process(false)
		return

	if _player.has_signal("died"):
		_player.connect("died", _on_player_died, CONNECT_ONE_SHOT)
	_build_indicator()
	_reset_countdown()


func _process(delta: float) -> void:
	if _death_requested or not is_instance_valid(_player):
		_hide_indicator()
		return

	var sprite := _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or not sprite.visible:
		_reset_countdown()
		return

	var visible_rect: Rect2 = get_viewport().get_visible_rect()
	var sprite_rect: Rect2 = _get_sprite_screen_rect(sprite)
	var fully_out_left: bool = sprite_rect.end.x <= visible_rect.position.x
	if not fully_out_left:
		_reset_countdown()
		return

	if not _counting_down:
		_counting_down = true
		_remaining_seconds = return_time_seconds
	else:
		_remaining_seconds = maxf(_remaining_seconds - delta, 0.0)

	_update_indicator(sprite_rect.get_center().y, visible_rect)
	if _remaining_seconds <= 0.0:
		_kill_player()


func _get_sprite_screen_rect(sprite: AnimatedSprite2D) -> Rect2:
	var frames := sprite.sprite_frames
	if frames == null or frames.get_frame_count(sprite.animation) <= 0:
		return Rect2(sprite.get_global_transform_with_canvas().origin, Vector2.ZERO)
	var texture := frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		return Rect2(sprite.get_global_transform_with_canvas().origin, Vector2.ZERO)

	var texture_size := Vector2(texture.get_size())
	var sprite_origin := sprite.offset
	if sprite.centered:
		sprite_origin -= texture_size * 0.5
	return sprite.get_global_transform_with_canvas() * Rect2(sprite_origin, texture_size)


func _build_indicator() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	_indicator = Control.new()
	_indicator.name = "LeftExitIndicator"
	_indicator.size = Vector2(90.0, 92.0)
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator.hide()
	_overlay.add_child(_indicator)

	var pointer_border := Polygon2D.new()
	pointer_border.position = Vector2(0.0, 19.0)
	pointer_border.polygon = PackedVector2Array([
		Vector2(20.0, 0.0), Vector2(0.0, 12.0), Vector2(20.0, 24.0)
	])
	pointer_border.color = ALERT_RED
	_indicator.add_child(pointer_border)

	var panel := PanelContainer.new()
	panel.name = "AlertPanel"
	panel.position = Vector2(15.0, 6.0)
	panel.size = Vector2(62.0, 48.0)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_COLOR
	panel_style.border_color = ALERT_RED
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", panel_style)
	_indicator.add_child(panel)

	var arrow_label := Label.new()
	arrow_label.name = "Direction"
	arrow_label.text = "<"
	arrow_label.custom_minimum_size = Vector2(52.0, 38.0)
	arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow_label.add_theme_font_override("font", HUD_FONT)
	arrow_label.add_theme_font_size_override("font_size", 25)
	arrow_label.add_theme_color_override("font_color", ALERT_RED)
	arrow_label.add_theme_color_override("font_outline_color", Color.BLACK)
	arrow_label.add_theme_constant_override("outline_size", 4)
	panel.add_child(arrow_label)

	var pointer_core := Polygon2D.new()
	pointer_core.position = Vector2(3.0, 21.0)
	pointer_core.polygon = PackedVector2Array([
		Vector2(15.0, 0.0), Vector2(3.0, 10.0), Vector2(15.0, 20.0)
	])
	pointer_core.color = PANEL_COLOR
	_indicator.add_child(pointer_core)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "CountdownBar"
	_progress_bar.position = Vector2(18.0, 58.0)
	_progress_bar.size = Vector2(60.0, 8.0)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = Color("#292d34")
	bar_background.border_color = Color("#080b10")
	bar_background.set_border_width_all(1)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = ALERT_RED
	_progress_bar.add_theme_stylebox_override("background", bar_background)
	_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	_indicator.add_child(_progress_bar)

	_timer_label = Label.new()
	_timer_label.name = "CountdownText"
	_timer_label.position = Vector2(0.0, 68.0)
	_timer_label.size = Vector2(90.0, 20.0)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_label.add_theme_font_override("font", HUD_FONT)
	_timer_label.add_theme_font_size_override("font_size", 10)
	_timer_label.add_theme_color_override("font_color", TEXT_COLOR)
	_timer_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_timer_label.add_theme_constant_override("outline_size", 3)
	_indicator.add_child(_timer_label)


func _update_indicator(screen_y: float, visible_rect: Rect2) -> void:
	var max_y := maxf(
		visible_rect.position.y + screen_edge_margin,
		visible_rect.end.y - _indicator.size.y - screen_edge_margin
	)
	_indicator.position = Vector2(
		visible_rect.position.x + screen_edge_margin,
		clampf(screen_y - _indicator.size.y * 0.5, visible_rect.position.y + screen_edge_margin, max_y)
	)
	_indicator.show()
	_progress_bar.value = 100.0 * _remaining_seconds / maxf(return_time_seconds, 0.001)
	_timer_label.text = "%0.1f s" % _remaining_seconds


func _reset_countdown() -> void:
	_counting_down = false
	_remaining_seconds = return_time_seconds
	_hide_indicator()


func _hide_indicator() -> void:
	if is_instance_valid(_indicator):
		_indicator.hide()


func _kill_player() -> void:
	if _death_requested or not is_instance_valid(_player):
		return
	_death_requested = true
	_hide_indicator()

	# O limite é fatal mesmo se o jogador estiver sob invencibilidade.
	if _player.has_method("die"):
		_player.call("die")
		return

	var power_ups := _player.get_node_or_null("PowerUps")
	if power_ups != null and power_ups.has_method("is_invincible") and power_ups.call("is_invincible"):
		if power_ups.has_method("clear_effects"):
			power_ups.call("clear_effects")

	var health := maxi(1, int(_player.get("health")))
	if _player.has_method("take_damage"):
		_player.call("take_damage", health)


func _on_player_died() -> void:
	_death_requested = true
	_reset_countdown()
