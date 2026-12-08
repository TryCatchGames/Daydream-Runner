extends "res://Scripts/inimigo_diabo_voador.gd"
## A variante de campanha reutiliza o ataque e a cadência do demônio voador.

signal health_changed(current: float, maximum: float)
signal defeated

@export var flight_bounds := Rect2(130, 414, 1020, 124)


func _ready() -> void:
	super._ready()
	health = vida_maxima


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	position = position.clamp(flight_bounds.position, flight_bounds.end)


func take_damage(amount: float = 1.0, attacker: Node2D = null) -> void:
	var previous := health
	super.take_damage(amount, attacker)
	if health < previous:
		health_changed.emit(health, vida_maxima)
		if morreu:
			defeated.emit()


func stop_battle() -> void:
	set_physics_process(false)
	animated_sprite.pause()
