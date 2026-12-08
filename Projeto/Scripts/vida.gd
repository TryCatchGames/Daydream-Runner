extends HudFrame

const HEART_FULL := preload("res://Sprites/HUD/full_heart.png")
const HEART_HALF := preload("res://Sprites/HUD/half_heart.png")
const HEART_EMPTY := preload("res://Sprites/HUD/empty_heart.png")
const HEART_BLINK_FULL := preload("res://Sprites/HUD/blink_full_heart.png")
const HEART_BLINK_HALF := preload("res://Sprites/HUD/blink_half_heart.png")

@export var heart_size := Vector2(54, 44)
@export var heart_spacing := 4
@export_range(1, 8) var hearts_per_row := 6
@export_range(1.0, 1.5, 0.05) var heart_visual_zoom := 1.25
@export_range(0.0, 4.0, 0.1, "suffix:px") var idle_amplitude := 2.0
@export_range(0.0, 5.0, 0.1) var idle_speed := 2.6
@export_range(0.03, 0.5, 0.01) var blink_interval := 0.085
@export_range(1, 5) var blink_cycles := 3
@export_range(0.0, 0.3, 0.01) var heal_pulse := 0.13

var player: Node
var _hearts: Array[TextureRect] = []
var _feedback: Tween
var _health := -1
var _phase := 0.0

@onready var _slots: HFlowContainer = $Hearts


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_slots.add_theme_constant_override("h_separation", heart_spacing)
	_slots.add_theme_constant_override("v_separation", heart_spacing)
	_connect_to_player.call_deferred()


func _connect_to_player() -> void:
	if not is_inside_tree():
		return
	player = get_tree().get_first_node_in_group("player")
	if player == null or not player.has_signal(&"health_changed"):
		return
	player.connect(&"health_changed", _on_health_changed)
	_on_health_changed(int(player.get("health")), int(player.call("get_max_health")))


func _exit_tree() -> void:
	if _feedback:
		_feedback.kill()
	if is_instance_valid(player) and player.is_connected(&"health_changed", _on_health_changed):
		player.disconnect(&"health_changed", _on_health_changed)


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * idle_speed, TAU)
	for index in _hearts.size():
		var heart := _hearts[index]
		heart.position.y = sin(_phase - index * 0.72) * idle_amplitude if index * 2 < _health else 0.0


func _on_health_changed(current_health: int, maximum_health: int) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var capacity := maxi(0, maximum_health)
	var health := clampi(current_health, 0, capacity)
	var count := ceili(capacity / 2.0)
	if health == _health and count == _hearts.size():
		return
	if _feedback:
		_feedback.kill()
	var previous := _health
	_health = health
	_set_slots(count)
	for index in count:
		var sprite := _hearts[index]
		var units := clampi(health - index * 2, 0, 2)
		sprite.texture = [HEART_EMPTY, HEART_HALF, HEART_FULL][units]
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2.ONE * heart_visual_zoom
	if previous < 0 or count == 0:
		return
	if health < previous:
		_blink(clampi(health >> 1, 0, count - 1))
	elif health > previous:
		_heal(previous >> 1, (health - 1) >> 1)


func _set_slots(count: int) -> void:
	var columns := clampi(count, 1, hearts_per_row)
	_slots.custom_minimum_size.x = columns * heart_size.x + (columns - 1) * heart_spacing
	while _hearts.size() < count:
		var slot := Control.new()
		slot.custom_minimum_size = heart_size
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slots.add_child(slot)
		var sprite := TextureRect.new()
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.size = heart_size
		sprite.pivot_offset = heart_size * 0.5
		slot.add_child(sprite)
		_hearts.append(sprite)
	while _hearts.size() > count:
		var slot := _hearts.pop_back().get_parent() as Control
		_slots.remove_child(slot)
		slot.queue_free()


func _blink(index: int) -> void:
	var heart := _hearts[index]
	var resting := heart.texture
	var flash := HEART_BLINK_FULL if resting == HEART_FULL else HEART_BLINK_HALF
	_feedback = create_tween()
	for cycle in blink_cycles:
		_feedback.tween_callback(heart.set.bind("texture", flash))
		_feedback.tween_interval(blink_interval)
		_feedback.tween_callback(heart.set.bind("texture", resting))
		_feedback.tween_interval(blink_interval)


func _heal(first: int, last: int) -> void:
	_feedback = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for index in range(first, last + 1):
		var heart := _hearts[index]
		heart.modulate = Color(1.4, 1.3, 1.45)
		heart.scale = Vector2.ONE * (heart_visual_zoom + heal_pulse)
		_feedback.tween_property(heart, "scale", Vector2.ONE * heart_visual_zoom, 0.27)
		_feedback.tween_property(heart, "modulate", Color.WHITE, 0.3)
