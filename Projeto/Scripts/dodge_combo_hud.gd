@tool
extends Control
## O placar fornece o estado. Os tweens só interpolam a apresentação.

const SEGMENTS := 10
const LOSS_COLOR := Color("#ff777d")
const INK := Color("#171223")
const BRIGHT := Color("#fff2da")

@export var score: ScoreSystem
@export_group("Aparência")
@export var neutral_color := Color("#f3d7a9")
@export var first_tier_color := Color("#83edd0")
@export var second_tier_color := Color("#b4abff")
@export var top_tier_color := Color("#ffd36e")
@export_group("Animações")
@export_range(0.05, 0.5, 0.01, "suffix:s") var step_duration := 0.16
@export_range(0.15, 0.8, 0.01, "suffix:s") var tier_duration := 0.34
@export_range(0.2, 1.5, 0.01, "suffix:s") var loss_duration := 0.54
@export_range(1.0, 1.4, 0.01) var count_pulse := 1.12

@onready var _count: Label = $Count
@onready var _multiplier: Label = $Multiplier
@onready var _scope: Label = $Scope
@onready var _caption: Label = $Caption
@onready var _loss: Label = $Loss

var _tier := 0
var _accent := Color.WHITE
var _fill := 0.0
var _target_fill := 0.0
var _spark := 0.0
var _fracture := 0.0
var _showing_loss := false
var _changing_tier := false
var _visibility_tween: Tween
var _count_tween: Tween
var _bar_tween: Tween
var _tier_tween: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	hide()
	if score != null:
		score.combo_changed.connect(_on_combo_changed)
		if score.get_current_combo() > 0:
			_on_combo_changed(score.get_current_combo())


func _on_combo_changed(count: int) -> void:
	if count == 0:
		if visible and not _showing_loss:
			_play_loss()
		return
	var entering := not visible or _showing_loss
	if entering:
		_enter()
	var previous_tier := _tier
	_tier = score.get_combo_tier()
	_target_fill = score.get_combo_progress()
	_count.text = str(count).pad_zeros(2)
	_count.add_theme_font_size_override("font_size", mini(17, int(90.0 / _count.text.length())))
	_multiplier.text = _format_multiplier(score.get_combo_multiplier())
	_multiplier.add_theme_font_size_override("font_size", mini(25, int(111.0 / _multiplier.text.length())))
	if _tier == DodgeComboRules.LAST_TIER:
		_caption.text = "MULTIPLICADOR MÁXIMO"
	else:
		_caption.text = "PRÓXIMO  %s" % _format_multiplier(score.get_tier_multiplier(_tier + 1))
	_pulse_count()
	if _tier > previous_tier:
		_celebrate_tier()
	elif not _changing_tier and not is_equal_approx(_fill, _target_fill):
		_stop(_bar_tween)
		_bar_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_bar_tween.tween_method(_set_fill, _fill, _target_fill, step_duration)


func _enter() -> void:
	_stop(_visibility_tween)
	_showing_loss = false
	_changing_tier = false
	_tier = 0
	_set_fill(0.0)
	_set_spark(0.0)
	_set_accent(neutral_color)
	_fracture = 0.0
	_set_loss_labels(false)
	modulate.a = 0.0
	show()
	_visibility_tween = create_tween()
	_visibility_tween.tween_property(self, "modulate:a", 1.0, step_duration)


func _pulse_count() -> void:
	_stop(_count_tween)
	_count.pivot_offset = Vector2(0.0, _count.size.y / 2.0)
	_count.scale = Vector2.ONE * count_pulse
	_count_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_count_tween.tween_property(_count, "scale", Vector2.ONE, step_duration)


func _celebrate_tier() -> void:
	_stop(_bar_tween)
	_stop(_tier_tween)
	_changing_tier = true
	var start := _fill
	_multiplier.pivot_offset = Vector2(_multiplier.size.x - 4.0, _multiplier.size.y / 2.0)
	_multiplier.scale = Vector2.ONE * 1.16
	_set_spark(1.0)
	_tier_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_tier_tween.tween_method(_set_spark, 1.0, 0.0, tier_duration)
	_tier_tween.tween_method(_set_accent, _accent, _tier_color(), tier_duration * 0.6)
	_tier_tween.tween_property(_multiplier, "scale", Vector2.ONE, tier_duration)
	_tier_tween.tween_method(
		func(time: float) -> void:
			if time < 0.42:
				_set_fill(lerpf(start, 1.0, time / 0.42))
			elif _tier == DodgeComboRules.LAST_TIER:
				_set_fill(1.0)
			else:
				_set_fill(lerpf(1.0, _target_fill, (time - 0.42) / 0.58)),
		0.0, 1.0, tier_duration
	)
	_tier_tween.chain().tween_callback(func() -> void: _changing_tier = false)


func _play_loss() -> void:
	_stop(_count_tween)
	_stop(_bar_tween)
	_stop(_tier_tween)
	_stop(_visibility_tween)
	_showing_loss = true
	_changing_tier = false
	_multiplier.scale = Vector2.ONE
	_set_loss_labels(true)
	_set_spark(0.35)
	_set_accent(LOSS_COLOR)
	modulate.a = 1.0
	_visibility_tween = create_tween().set_parallel()
	_visibility_tween.tween_method(_set_fracture, 0.0, 1.0, loss_duration)
	_visibility_tween.tween_property(self, "modulate:a", 0.0, loss_duration * 0.45).set_delay(loss_duration * 0.55)
	_visibility_tween.chain().tween_callback(hide)


func _set_loss_labels(losing: bool) -> void:
	_count.visible = not losing
	_multiplier.visible = not losing
	_scope.visible = not losing
	_caption.visible = not losing
	_loss.visible = losing


func _tier_color() -> Color:
	match _tier:
		1: return first_tier_color
		2: return second_tier_color
		3: return top_tier_color
		_: return neutral_color


func _set_accent(color: Color) -> void:
	_accent = color
	_multiplier.modulate = color
	_caption.modulate = BRIGHT.lerp(color, 0.6)
	queue_redraw()


func _set_fill(value: float) -> void:
	_fill = value
	queue_redraw()


func _set_spark(value: float) -> void:
	_spark = value
	queue_redraw()


func _set_fracture(value: float) -> void:
	_fracture = value
	queue_redraw()


func _draw() -> void:
	var panel := Rect2(Vector2.ZERO, size.floor())
	var edge := neutral_color if Engine.is_editor_hint() else _accent.lerp(BRIGHT, _spark * 0.65)
	_draw_stepped_rect(Rect2(Vector2(2, 4), panel.size), Color("#090712b8"))
	_draw_stepped_rect(panel, edge.darkened(0.48))
	_draw_stepped_rect(panel.grow(-2), Color("#1c152bef"))
	draw_rect(Rect2(8, 3, panel.size.x - 16, 2), Color("#40324e"))
	draw_rect(Rect2(8, panel.size.y - 5, panel.size.x - 16, 2), Color("#2e233e"))
	for corner: float in [6.0, panel.size.x - 16.0]:
		draw_rect(Rect2(corner, 5, 10, 2), edge)
		draw_rect(Rect2(corner, panel.size.y - 7, 10, 2), edge)
	_draw_badge(edge)
	_draw_bar(edge)
	if _spark > 0.0 and not _showing_loss:
		var distance := roundf((1.0 - _spark) * 16.0)
		var light := Color(BRIGHT, _spark)
		_draw_star(Vector2(panel.size.x - 12 + distance, 13 - distance), light)
		_draw_star(Vector2(88 - distance, 35 + distance / 2.0).round(), light)


func _draw_stepped_rect(rect: Rect2, color: Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(4, 0), rect.size - Vector2(8, 0)), color)
	draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(2, rect.size.y - 4)), color)
	draw_rect(Rect2(rect.end.x - 4, rect.position.y + 2, 2, rect.size.y - 4), color)
	draw_rect(Rect2(rect.position + Vector2(0, 4), Vector2(2, rect.size.y - 8)), color)
	draw_rect(Rect2(rect.end.x - 2, rect.position.y + 4, 2, rect.size.y - 8), color)


func _draw_badge(edge: Color) -> void:
	_draw_stepped_rect(Rect2(13, 14, 26, 28), INK)
	draw_rect(Rect2(16, 40, 20, 2), edge.darkened(0.42))
	if _tier == DodgeComboRules.LAST_TIER and not _showing_loss:
		_draw_star(Vector2(26, 27), edge)
		draw_rect(Rect2(24, 25, 4, 4), BRIGHT)
		draw_rect(Rect2(17, 21, 2, 2), edge)
		draw_rect(Rect2(33, 33, 2, 2), edge)
	else:
		# Raio desenhado em blocos inteiros para manter o contorno pixelado.
		draw_rect(Rect2(24, 18, 7, 4), edge)
		draw_rect(Rect2(21, 22, 8, 4), edge)
		draw_rect(Rect2(19, 26, 14, 4), edge)
		draw_rect(Rect2(25, 30, 6, 4), edge)
		draw_rect(Rect2(23, 34, 4, 4), edge)


func _draw_bar(edge: Color) -> void:
	var width := (size.x - 26.0) / SEGMENTS
	draw_rect(Rect2(10, 49, size.x - 20, 13), INK)
	for index in SEGMENTS:
		var start := roundf(13 + index * width)
		var slot := Rect2(start, 51, roundf(13 + (index + 1) * width) - start - 3, 8)
		draw_rect(slot, Color("#3e304e"))
		var portion := clampf(_fill * SEGMENTS - index, 0.0, 1.0)
		if portion <= 0.0:
			continue
		var split := clampf(_fracture * 1.7 - index * 0.07, 0.0, 1.0)
		slot.position.y += roundf(split * (3.0 + float(index % 3) * 2.0))
		slot.size.x = maxf(1.0, roundf(slot.size.x * portion * (1.0 - split * 0.8)))
		var color := Color(edge, 1.0 - split)
		draw_rect(slot, color.darkened(0.18))
		draw_rect(Rect2(slot.position, Vector2(slot.size.x, 2.0)), color.lightened(0.28))


func _draw_star(center: Vector2, color: Color) -> void:
	draw_rect(Rect2(center - Vector2(1, 5), Vector2(2, 10)), color)
	draw_rect(Rect2(center - Vector2(5, 1), Vector2(10, 2)), color)


static func _format_multiplier(value: float) -> String:
	var formatted := String.num(value, 2)
	if formatted.contains("."):
		formatted = formatted.rstrip("0").trim_suffix(".")
	return "x%s" % formatted.replace(".", ",")


static func _stop(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
