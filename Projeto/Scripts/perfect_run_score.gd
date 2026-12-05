extends VBoxContainer
## Apresenta um resultado já consolidado. O tween só altera a interface.

signal celebration_finished

const FONT_SIZE := 44
const BADGE_SIZE := Vector2(90, 35)

@export_group("Celebração")
@export_range(0.75, 1.55, 0.05, "suffix:s") var duration := 1.2
@export_range(1.0, 1.35, 0.01) var badge_overshoot := 1.22
@export var gold := Color("#ffd36e")
@export var highlight := Color("#fff3cb")
@export_group("Partículas")
@export_range(0, 100, 1) var particle_count := 51
@export_range(0.4, 1.4, 0.05) var spread := 1.0
@export_range(0.0, 450.0, 5.0, "suffix:px/s²") var gravity := 155.0
@export_range(0.0, 1.0, 0.05) var pulse_strength := 0.56
@export var palette := PackedColorArray([
	Color("#ffd36e"), Color("#ffe789"), Color("#fff4be"), Color("#ff975c"),
	Color("#ff779e"), Color("#6de8ff"), Color("#8df5d5"), Color("#c19bff"),
])

@onready var _score_line: Control = $ScoreLine
@onready var _score: Label = $ScoreLine/FinalScore
@onready var _badge: Label = $ScoreLine/Multiplier
@onready var _ribbon: Control = $Ribbon
@onready var _chime: AudioStreamPlayer = $Reward

class Confetti:
	var offset: Vector2
	var velocity: Vector2
	var starting_angle: float
	var spin: float
	var color: Color
	var size: int
	var shape: int
	var delay: float
	var lifetime: float

var _tween: Tween
var _particles: Array[Confetti] = []
var _sample_score := "00000"
var _time := 1.0
var _badge_scale := 1.0
var _ribbon_alpha := 0.0


func _ready() -> void:
	_score_line.resized.connect(_fit_score)


func present(final_score: int, victory: ScoreSystem.Victory = null, suspense := 0.38) -> void:
	if _tween != null:
		_tween.kill()
	_chime.stop()
	_particles.clear()
	var perfect := victory != null and victory.perfect_run
	_ribbon.visible = perfect
	_badge.visible = perfect
	$Ribbon/Hint.text = "Sem sofrer dano • Teto atingido" if perfect and victory.capped else "Fase concluída sem sofrer dano"
	_sample_score = "%05d" % final_score
	_score.text = _sample_score
	_score.add_theme_color_override("font_color", gold)
	_badge.add_theme_color_override("font_color", highlight)
	_time = 1.0
	_set_badge(1.0, 1.0)
	_set_ribbon(1.0)
	_fit_score()
	if perfect and not victory.celebration_started:
		victory.celebration_started = true
		_seed_particles()
		_prepare_reveal(victory)
		_tween = create_tween()
		_tween.tween_interval(suspense)
		_tween.tween_callback(_chime.play)
		_tween.tween_method(_animate.bind(victory), 0.0, 1.0, duration)
		_tween.finished.connect(_finish_reveal)
	queue_redraw()


func is_animating() -> bool:
	return _tween != null and _tween.is_running()


func _prepare_reveal(victory: ScoreSystem.Victory) -> void:
	_score.text = "%05d" % victory.base_score
	_time = -1.0
	_set_badge(0.18, 0.0)
	_set_ribbon(0.0)


func _fit_score() -> void:
	var font := _score.get_theme_font("font")
	var available := _score_line.size.x - (BADGE_SIZE.x + 26.0 if _badge.visible else 0.0)
	var ideal_width := font.get_string_size(_sample_score, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var fitted_size := clampi(floori(FONT_SIZE * available / ideal_width), 1, FONT_SIZE)
	_score.add_theme_font_size_override("font_size", fitted_size)
	var score_width := font.get_string_size(_sample_score, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted_size).x
	_badge.position = Vector2(roundf(score_width + 17.0), 4.0)
	queue_redraw()


func _animate(progress: float, victory: ScoreSystem.Victory) -> void:
	_time = progress
	var count := clampf((progress - 0.08) / 0.64, 0.0, 1.0)
	var gain := victory.final_score - victory.base_score
	var eased_count := 1.0 - pow(1.0 - count, 3.0)
	_score.text = "%05d" % (victory.base_score + roundi(gain * eased_count))
	var shine := maxf(0.0, 1.0 - absf(progress - 0.72) / 0.20)
	_score.add_theme_color_override("font_color", gold.lerp(highlight, shine))

	var punch := ease(clampf(progress / 0.12, 0.0, 1.0), 0.32)
	var settle := ease(clampf((progress - 0.12) / 0.21, 0.0, 1.0), 0.44)
	var overshoot := lerpf(0.18, badge_overshoot, punch)
	_set_badge(lerpf(overshoot, 1.0, settle), clampf(progress * 27.0, 0.0, 1.0))
	_set_ribbon(ease(clampf((progress - 0.45) / 0.28, 0.0, 1.0), 0.52))
	queue_redraw()


func _finish_reveal() -> void:
	_score.text = _sample_score
	_particles.clear()
	queue_redraw()
	celebration_finished.emit()


func _set_badge(factor: float, opacity: float) -> void:
	_badge_scale = factor
	_badge.pivot_offset = BADGE_SIZE * 0.5
	_badge.scale = Vector2.ONE * factor
	_badge.modulate.a = opacity


func _set_ribbon(opacity: float) -> void:
	_ribbon_alpha = opacity
	_ribbon.modulate.a = opacity


func _seed_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for index in particle_count:
		var particle := Confetti.new()
		var angle := index * 2.39996 + rng.randf_range(-0.18, 0.18)
		var direction := Vector2.from_angle(angle)
		particle.shape = index % 6
		var speed := rng.randf_range(190.0, 540.0) * spread
		var horizontal := 0.72 if direction.x > 0.0 else 1.05
		particle.offset = direction * Vector2(rng.randf_range(23, 41), rng.randf_range(14, 25)) * spread
		particle.velocity = direction * speed * Vector2(horizontal, 0.66) + Vector2(-26, -19)
		particle.starting_angle = rng.randf_range(0.0, TAU)
		particle.spin = rng.randf_range(-11.0, 11.0)
		particle.size = rng.randi_range(2, 4) if particle.shape < 2 else rng.randi_range(3, 7)
		particle.color = gold
		if not palette.is_empty() and index % 4 != 0:
			particle.color = palette[index % palette.size()]
		particle.delay = rng.randf_range(0.16, 0.32) if particle.shape == 1 else rng.randf_range(0.0, 0.065)
		particle.lifetime = rng.randf_range(0.45, 0.77)
		_particles.append(particle)


func _draw() -> void:
	if not is_node_ready() or not _badge.visible:
		return
	var center := (_badge.position + BADGE_SIZE * 0.5).round()
	if _time >= 0.0 and _time < 1.0:
		_draw_pulse(center)
		_draw_confetti(center)
	if _badge.modulate.a > 0.0:
		_draw_badge(center)
	if _ribbon_alpha > 0.0:
		_draw_ribbon()


func _draw_pulse(center: Vector2) -> void:
	var life := clampf(_time / 0.46, 0.0, 1.0)
	var light := (1.0 - life) * pulse_strength
	if light <= 0.0:
		return
	var reach := 48.0 + ease(life, 0.42) * 52.0 * spread
	for index in 3:
		var radius := reach + index * 8.0
		var glow := Color(gold, light * (0.17 - index * 0.043))
		draw_colored_polygon(_beveled_box(center, Vector2(radius * 2.0, radius * 0.67), 13.0), glow)
	for index in 12:
		var ray := Vector2.from_angle(index * TAU / 12.0)
		var tip := (center + ray * reach * Vector2(1.0, 0.52)).round()
		draw_line(tip, tip + ray * (4.0 + 9.0 * (1.0 - life)), Color(highlight, light), 2.0)


func _draw_confetti(center: Vector2) -> void:
	for particle in _particles:
		var age := _time - particle.delay
		if age < 0.0 or age >= particle.lifetime:
			continue
		var distance := age / (1.0 + age * 2.0)
		var point := (center + particle.offset + particle.velocity * distance + Vector2(0, gravity * 0.5 * age * age)).round()
		var horizontal_edge := minf(point.x + 8.0, size.x + 8.0 - point.x)
		var vertical_edge := minf(point.y + 31.0, 97.0 - point.y)
		var edge_fade := clampf(minf(horizontal_edge, vertical_edge) / 21.0, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.33, 1.0, age / particle.lifetime)
		var color := Color(particle.color, fade * edge_fade)
		if particle.shape < 2:
			var twinkle := 0.68 + 0.32 * cos((age * 4.0 + particle.starting_angle) * TAU)
			_draw_star(point, particle.size, Color(color, color.a * twinkle))
		else:
			var angle := particle.starting_angle + particle.spin * age
			var height := particle.size * (1.0 if particle.shape % 2 == 0 else 0.5)
			if particle.shape == 3 and age < 0.28:
				var trail := particle.velocity.normalized() * 11.0
				draw_line(point - trail, point, Color(color, color.a * (0.28 - age)), 2.0)
			draw_set_transform(point, angle)
			draw_rect(Rect2(-particle.size * 0.5, -height * 0.5, particle.size, height), color)
			draw_set_transform(Vector2.ZERO)


func _draw_badge(center: Vector2) -> void:
	var opacity := _badge.modulate.a
	var plate := BADGE_SIZE * _badge_scale
	if plate.y < 10.0:
		return
	draw_colored_polygon(_beveled_box(center + Vector2(0, 3), plate, 6.0), Color("#27172b", opacity))
	draw_colored_polygon(_beveled_box(center, plate, 6.0), Color(gold, opacity))
	draw_colored_polygon(_beveled_box(center, plate - Vector2(4, 4), 5.0), Color("#502b30", opacity))
	draw_colored_polygon(_beveled_box(center, plate - Vector2(8, 8), 4.0), Color("#341a29", opacity))
	var edge := center - Vector2(plate.x * 0.5 - 10.0, plate.y * 0.5 - 4.0)
	draw_rect(Rect2(edge.round(), Vector2(18, 2) * _badge_scale), Color(highlight, opacity * 0.85))
	for side in [-1, 1]:
		_draw_star((center + Vector2(side * 32.0 * _badge_scale, 0)).round(), 1, Color(gold, opacity))


func _draw_ribbon() -> void:
	var position_in_card := _ribbon.position.round()
	var bounds := _ribbon.size
	var center := position_in_card + bounds * 0.5
	draw_colored_polygon(_beveled_box(center, bounds, 7.0), Color("#312234", _ribbon_alpha))
	draw_rect(Rect2(position_in_card + Vector2(8, 0), Vector2(bounds.x - 16.0, 1.0)), Color(gold, _ribbon_alpha * 0.62))
	draw_rect(Rect2(position_in_card + Vector2(8, bounds.y - 1), Vector2(bounds.x - 16.0, 1.0)), Color(gold, _ribbon_alpha * 0.26))
	_draw_star(position_in_card + Vector2(20, 15), 2, Color(gold, _ribbon_alpha))
	_draw_star(position_in_card + Vector2(bounds.x - 20, 15), 2, Color(gold, _ribbon_alpha))


func _draw_star(point: Vector2, pixel: int, color: Color) -> void:
	var half := pixel * 0.5
	draw_rect(Rect2(point - Vector2(half, 2.5 * pixel), Vector2(pixel, 5 * pixel)), color)
	draw_rect(Rect2(point - Vector2(2.5 * pixel, half), Vector2(5 * pixel, pixel)), color)
	draw_rect(Rect2(point - Vector2.ONE * half, Vector2.ONE * pixel), Color(highlight, color.a))


func _beveled_box(center: Vector2, bounds: Vector2, corner: float) -> PackedVector2Array:
	var left := roundf(center.x - bounds.x * 0.5)
	var right := roundf(center.x + bounds.x * 0.5)
	var top := roundf(center.y - bounds.y * 0.5)
	var bottom := roundf(center.y + bounds.y * 0.5)
	var cut := minf(corner, minf(bounds.x, bounds.y) * 0.4)
	return PackedVector2Array([
		Vector2(left + cut, top), Vector2(right - cut, top), Vector2(right, top + cut),
		Vector2(right, bottom - cut), Vector2(right - cut, bottom), Vector2(left + cut, bottom),
		Vector2(left, bottom - cut), Vector2(left, top + cut),
	])
