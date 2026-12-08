extends CharacterBody2D

const BONE_SCENE: PackedScene = preload("res://Scenes/Outros/osso.tscn")
const HIT_FLASH_SHADER := preload("res://Shaders/hit_flash.gdshader")
const SCORE_SOURCE: StringName = &"enemy_defeated"

signal died
signal health_changed(current_health: float, max_health: float)
signal projectile_fired(projectile: Area2D)

@export_group("Combate")
@export_range(1, 100, 1) var max_health := 2
@export_range(1, 20, 1) var damage := 1
@export_range(0.0, 500.0, 1.0, "suffix:px/s") var move_speed := 95.0
@export_range(0.0, 500.0, 1.0, "suffix:px/s") var retreat_speed := 75.0
@export_range(1.0, 1200.0, 1.0, "suffix:px") var shoot_range := 480.0
@export_range(0.0, 600.0, 1.0, "suffix:px") var min_safe_distance := 145.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var shoot_cooldown := 2.5
@export_range(0.0, 200.0, 1.0, "suffix:px") var direction_tolerance := 8.0
@export_range(0.0, 300.0, 1.0, "suffix:px") var vertical_tolerance := 150.0

@export_group("Disparo")
@export_range(0.1, 4.0, 0.1) var animation_speed_scale := 1.3
@export_range(0, 9, 1) var shoot_frame := 7
@export var bone_scene: PackedScene = BONE_SCENE
@export var aim_at_player := true

@export_group("Hit feedback")
@export_range(0.5, 4.0, 0.1) var hurt_animation_speed_scale := 2.0
@export_range(0.0, 1.0, 0.05) var flash_duration := 0.12

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var fire_point: Marker2D = $AnimatedSprite2D/PontoDisparo
@onready var audio_throw: AudioStreamPlayer = $Throw
@onready var audio_die: AudioStreamPlayer = $Morte

var health := 2.0
var shoot_cooldown_timer := 0.0
var _player: Node2D
var _facing_right := true
var _is_shooting := false
var _is_hurt := false
var _is_dead := false
var _projectile_spawned := false
var _marker_origin_x := 21.0
var _score_awarded := false
var _damage_flash_tween: Tween
var _flash_material: ShaderMaterial


func _ready() -> void:
	add_to_group("inimigo")
	health = max_health
	collision_layer = 2
	collision_mask = 1
	_marker_origin_x = absf(fire_point.position.x)
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	animated_sprite.material = _flash_material
	animated_sprite.animation_changed.connect(_on_animation_changed)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	if animated_sprite.sprite_frames.has_animation(&"Attack"):
		animated_sprite.sprite_frames.set_animation_loop(&"Attack", false)
	if animated_sprite.sprite_frames.has_animation(&"Dano"):
		animated_sprite.sprite_frames.set_animation_loop(&"Dano", false)
	if animated_sprite.sprite_frames.has_animation(&"Morte"):
		animated_sprite.sprite_frames.set_animation_loop(&"Morte", false)
	for animation_name in [&"Idle", &"Walk", &"Jump"]:
		if animated_sprite.sprite_frames.has_animation(animation_name):
			animated_sprite.sprite_frames.set_animation_loop(animation_name, true)
	animated_sprite.speed_scale = animation_speed_scale
	animated_sprite.play("Idle")
	health_changed.emit(health, max_health)


func is_ground_enemy() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	shoot_cooldown_timer = maxf(shoot_cooldown_timer - delta, 0.0)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0

	if _is_shooting or _is_hurt:
		velocity.x = 0.0
		move_and_slide()
		return

	_player = _find_player() if not is_instance_valid(_player) else _player
	if not is_instance_valid(_player):
		velocity.x = 0.0
		_play_locomotion_animation()
		move_and_slide()
		return

	var dx := _player.global_position.x - global_position.x
	var distance_x := absf(dx)
	var distance_y := absf(_get_player_aim_position().y - fire_point.global_position.y)
	var toward_player := signf(dx)
	if is_zero_approx(toward_player):
		toward_player = 1.0 if _facing_right else -1.0
	if distance_x > direction_tolerance:
		_set_facing_right(dx > 0.0)

	var in_shooting_band := (
		distance_x >= min_safe_distance
		and distance_x <= shoot_range
		and distance_y <= vertical_tolerance
	)
	if in_shooting_band:
		velocity.x = 0.0
		if shoot_cooldown_timer <= 0.0:
			_start_shooting()
		else:
			_play_locomotion_animation()
	elif distance_x < min_safe_distance:
		velocity.x = -toward_player * retreat_speed
		_play_locomotion_animation()
	else:
		velocity.x = signf(dx) * move_speed
		_play_locomotion_animation()

	move_and_slide()


func _find_player() -> Node2D:
	var candidate := get_tree().get_first_node_in_group("player")
	return candidate as Node2D if candidate is Node2D else null


func _get_player_aim_position() -> Vector2:
	if not is_instance_valid(_player):
		return global_position
	var player_shape := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return player_shape.global_position if player_shape != null else _player.global_position


func _set_facing_right(value: bool) -> void:
	_facing_right = value
	animated_sprite.flip_h = not _facing_right
	fire_point.position.x = _marker_origin_x if _facing_right else -_marker_origin_x


func _start_shooting() -> void:
	_is_shooting = true
	_projectile_spawned = false
	shoot_cooldown_timer = shoot_cooldown
	velocity.x = 0.0
	animated_sprite.speed_scale = animation_speed_scale
	animated_sprite.play("Attack")
	_on_frame_changed()


func _on_animation_changed() -> void:
	_on_frame_changed()


func _on_frame_changed() -> void:
	if _is_dead or not _is_shooting or animated_sprite.animation != &"Attack":
		return
	if not _projectile_spawned and animated_sprite.frame >= shoot_frame:
		_projectile_spawned = true
		_spawn_bone()


func _spawn_bone() -> void:
	if not is_instance_valid(_player) or bone_scene == null:
		return
	var projectile := bone_scene.instantiate() as Area2D
	if projectile == null:
		return
	var shot_owner := get_tree().current_scene
	if shot_owner == null:
		shot_owner = get_parent()
	if shot_owner == null:
		projectile.queue_free()
		return
	var aim_position := _get_player_aim_position()
	projectile.call("configure_shot", fire_point.global_position, aim_position, 1.0 if _facing_right else -1.0)
	projectile.set("damage", damage)
	projectile.set("aim_at_player", aim_at_player)
	shot_owner.add_child(projectile)
	audio_throw.play()
	projectile_fired.emit(projectile)


func _on_animation_finished() -> void:
	match animated_sprite.animation:
		&"Attack":
			_is_shooting = false
			_play_locomotion_animation()
		&"Dano":
			_is_hurt = false
			animated_sprite.speed_scale = animation_speed_scale
			_play_locomotion_animation()
		&"Morte":
			queue_free()


func _play_locomotion_animation() -> void:
	if _is_dead or _is_shooting or _is_hurt:
		return
	animated_sprite.speed_scale = animation_speed_scale
	if absf(velocity.x) > 2.0:
		if animated_sprite.animation != &"Walk":
			animated_sprite.play("Walk")
	else:
		if animated_sprite.animation != &"Idle":
			animated_sprite.play("Idle")


func take_damage(amount: float = 1.0, _attacker: Node2D = null) -> void:
	if _is_dead or amount <= 0:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	_flash_white()
	if is_zero_approx(health):
		_die()
	elif not _is_shooting and not _is_hurt:
		_is_hurt = true
		velocity.x = 0.0
		animated_sprite.speed_scale = hurt_animation_speed_scale
		animated_sprite.play("Dano")


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_is_shooting = false
	_is_hurt = false
	body_shape.set_deferred("disabled", true)
	collision_layer = 0
	collision_mask = 0
	_award_score()
	died.emit()
	animated_sprite.speed_scale = animation_speed_scale
	animated_sprite.play("Morte")
	audio_die.play()


func _award_score() -> void:
	if _score_awarded:
		return
	_score_awarded = true
	var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score != null:
		score.award(SCORE_SOURCE)


func _flash_white() -> void:
	if _damage_flash_tween and _damage_flash_tween.is_running():
		_damage_flash_tween.kill()
	_flash_material.set_shader_parameter("flash_amount", 1.0)
	_damage_flash_tween = create_tween()
	_damage_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, flash_duration)


func _set_flash_amount(amount: float) -> void:
	_flash_material.set_shader_parameter("flash_amount", amount)
