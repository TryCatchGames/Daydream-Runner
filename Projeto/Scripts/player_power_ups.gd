class_name PlayerPowerUps
extends Node2D
## Efeitos locais ao jogador; a vida e a pontuação continuam nos sistemas existentes.

signal timed_effect_started(effect: StringName, duration: float)

@export_range(0, 20, 1, "or_greater") var max_extra_hearts := 3
var double_points_remaining := 0.0
var invincibility_remaining := 0.0
var _contact: Area2D
var _contact_shape: CollisionShape2D
@onready var player: CharacterBody2D = get_parent()
@onready var body_shape: CollisionShape2D = player.get_node("CollisionShape2D")
@onready var base_health: int = player.get_script().get_script_constant_map()["MAX_HEALTH"]

func _ready() -> void:
	player.connect("died", clear_effects)
	_contact = Area2D.new()
	_contact.collision_layer = 0
	_contact.collision_mask = 10
	_contact_shape = CollisionShape2D.new()
	_contact_shape.shape = body_shape.shape.duplicate()
	# Uma margem pequena detecta também corpos que a física mantém separados.
	_contact_shape.scale = Vector2(1.1, 1.1)
	_contact.add_child(_contact_shape)
	add_child(_contact)
	_contact.collision_layer = 0
	_contact.collision_mask = 10
	_contact.body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	double_points_remaining = maxf(0.0, double_points_remaining - delta)
	invincibility_remaining = maxf(0.0, invincibility_remaining - delta)
	_contact_shape.global_transform = body_shape.global_transform
	_contact_shape.scale = Vector2(1.1, 1.1)
	if is_invincible():
		for body in _contact.get_overlapping_bodies():
			try_defeat_on_contact(body)
	queue_redraw()

func activate_double_points(duration: float) -> void:
	double_points_remaining = maxf(duration, 0.0)
	timed_effect_started.emit(&"double_points", double_points_remaining)

func activate_invincibility(duration: float) -> void:
	invincibility_remaining = maxf(duration, 0.0)
	timed_effect_started.emit(&"invincibility", invincibility_remaining)
	queue_redraw()

func is_invincible() -> bool:
	return invincibility_remaining > 0.0

func get_health_capacity(normal_health: int) -> int:
	# Um coração extra pela metade continua visível; ao esvaziar, desaparece.
	var extra := maxi(0, int(player.get("health")) - normal_health)
	return normal_health + ceili(extra / 2.0) * 2

func restore_heart() -> void:
	var health := int(player.get("health"))
	var capacity := get_health_capacity(base_health)
	if health < capacity:
		health = mini(health + 2, capacity)
	else:
		health = maxi(health, mini(health + 2, base_health + max_extra_hearts * 2))
	player.set("health", health)
	player.emit_signal("health_changed", health, get_health_capacity(base_health))

func _on_body_entered(body: Node2D) -> void:
	if is_invincible():
		try_defeat_on_contact(body)
	elif body.is_in_group("inimigo_terrestre") and int(body.get("health")) > 0:
		player.call("take_damage", 1, body)

func try_defeat_on_contact(body: Node2D) -> bool:
	if (
		not is_invincible()
		or body.is_in_group("chefe_final")
		or not body.is_in_group("inimigo")
		or not body.has_method("take_damage")
	):
		return false
	var health := float(body.get("health"))
	if health <= 0.0:
		return false
	body.call("take_damage", health, player)
	return true

## Chamar também ao concluir uma fase sem remover o jogador da árvore.
func clear_effects() -> void:
	_reset_effects()
	if is_instance_valid(player):
		player.emit_signal("health_changed", int(player.get("health")), base_health)
	queue_redraw()

func _exit_tree() -> void:
	# Na desmontagem da cena, o HUD já pode ter saído da árvore.
	_reset_effects()

func _reset_effects() -> void:
	double_points_remaining = 0.0
	invincibility_remaining = 0.0
	if is_instance_valid(player):
		player.set("health", mini(int(player.get("health")), base_health))

func _draw() -> void:
	if not is_invincible() or not is_instance_valid(body_shape):
		return
	var center := to_local(body_shape.global_position)
	# Halo translúcido independente do material usado pelo feedback de dano.
	for ring in range(8):
		draw_circle(center, 24.0 + ring * 1.8, Color(1.0, 0.078, 0.078, 0.059))
