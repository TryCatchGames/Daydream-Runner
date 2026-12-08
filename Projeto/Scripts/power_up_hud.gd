extends VBoxContainer

var _effects: PlayerPowerUps

@onready var _score := $"../../Score"
@onready var _points: PowerUpCard = $DoublePoints
@onready var _invincibility: PowerUpCard = $Invincibility


func _ready() -> void:
	_bind_effects.call_deferred()


func _bind_effects() -> void:
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	_effects = player.get_node_or_null("PowerUps") as PlayerPowerUps
	if _effects != null:
		_effects.timed_effect_started.connect(_on_effect_started)


func _process(_delta: float) -> void:
	var points := 0.0
	var invincibility := 0.0
	if is_instance_valid(_effects):
		points = _effects.double_points_remaining
		invincibility = _effects.invincibility_remaining
	_points.update_remaining(points)
	_invincibility.update_remaining(invincibility)
	_score.set_double_points(points > 0.0)


func _on_effect_started(effect: StringName, duration: float) -> void:
	match effect:
		&"double_points":
			_points.start(duration)
			_score.set_double_points(duration > 0.0)
		&"invincibility":
			_invincibility.start(duration)
