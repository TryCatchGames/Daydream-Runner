class_name PowerUpCard
extends HudFrame

@export var caption := ""
@export var icon: Texture2D
@export_range(0.0, 0.4, 0.01) var fade_duration := 0.18

var _duration := 0.0
var _active := false
var _animation: Tween
var _last_seconds := -1

@onready var _normal_accent := accent
@onready var _time: Label = $Row/Data/Heading/Time
@onready var _bar: ProgressBar = $Row/Data/Bar
@onready var _fill := _bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat


func _ready() -> void:
	$Row/Icon.texture = icon
	$Row/Data/Heading/Name.text = caption
	_bar.add_theme_stylebox_override(&"fill", _fill)


func start(duration: float) -> void:
	_duration = duration
	if duration <= 0.0:
		return
	_active = true
	_last_seconds = -1
	show()
	if _animation:
		_animation.kill()
	modulate = Color(1.24, 1.2, 1.27, 0.75)
	_animation = create_tween()
	_animation.tween_property(self, ^"modulate", Color.WHITE, fade_duration)
	update_remaining(duration)


func update_remaining(remaining: float) -> void:
	if remaining > 0.0:
		if not _active:
			start(remaining)
			return
		# Também permite a leitura do estado inicial se o HUD entrou durante o efeito.
		_duration = maxf(_duration, remaining)
		var seconds := ceili(remaining)
		if seconds != _last_seconds:
			_last_seconds = seconds
			_time.text = "%ds" % seconds
			accent = Color("#ee92a3") if seconds <= 2 else _normal_accent
			_fill.bg_color = accent
		_bar.value = remaining / _duration
	elif _active:
		_active = false
		_bar.value = 0.0
		_time.text = "0s"
		if _animation:
			_animation.kill()
		_animation = create_tween()
		_animation.tween_property(self, ^"modulate:a", 0.0, fade_duration)
		_animation.tween_callback(hide)
