extends Node2D

const Leaderboard := preload("res://Scripts/leaderboard.gd")
const PlayerController := preload("res://Scripts/player.gd")
const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")
const EXTRA_HEART_SCENE: PackedScene = preload("res://Scenes/PowerUps/ExtraHeart.tscn")
const DOUBLE_POINTS_SCENE: PackedScene = preload("res://Scenes/PowerUps/DoublePoints.tscn")
const MENU := "res://Scenes/Menus/menu_principal.tscn"

@export_range(0, 99999, 1) var points_per_boss_hit := 25
@export_group("Power-ups da batalha")
@export_range(0, 2, 1) var max_extra_heart_spawns := 2
@export_range(0.0, 500.0, 1.0) var extra_heart_distance_behind_boss := 120.0
@export_range(0.0, 200.0, 1.0) var extra_heart_height_above_floor := 62.0
@export_range(0.0, 300.0, 1.0) var double_points_height_above_floor := 130.0
@onready var player: PlayerController = $Player
@onready var boss: InimigoBossFinal = $ChefeFinal
@onready var camera: Camera2D = $Camera2D
@onready var score: ScoreSystem = $HUD/ScoreSystem
@onready var boss_health: ProgressBar = $BossHUD/Health
@onready var defeat_screen: Control = $Interface/Defeat
@onready var boss_intro = $BossHUD/Intro

var _ended := false
var _last_boss_health := 0.0
var _last_player_health := 0
var _extra_heart_spawns := 0
var _phase2_active := false
var _phase2_player_damaged := false
var _phase2_initial_boss_health := 0.0
var _double_points_spawned := false


func _ready() -> void:
	SaveManager.on_stage_started(5)
	$HUD/PortadoCarro.hide()
	_last_player_health = player.health
	var hit := ScoreSource.new()
	hit.id = &"boss_hit"
	hit.points = points_per_boss_hit
	score.sources.append(hit)
	_last_boss_health = boss.health
	_update_boss_health(boss.health, boss.max_health)
	boss.health_changed.connect(_on_boss_hit)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.died.connect(_on_victory)
	boss.phase_transition_impact.connect(_on_boss_phase_transition_impact)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_defeat)
	%Retry.pressed.connect(_retry)
	%Menu.pressed.connect(_return_to_menu)
	boss_intro.modulate.a = 1.0
	boss_intro.show()
	var tween = create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(
		boss_intro,
		"modulate:a",
		0.0,
		1.0
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(boss_intro.hide)


func _update_boss_health(current: float, maximum: float) -> void:
	boss_health.max_value = maximum
	boss_health.value = current


func _on_boss_hit(current: float, maximum: float) -> void:
	_update_boss_health(current, maximum)
	if current < _last_boss_health and not _ended:
		score.award(&"boss_hit")
	_last_boss_health = current
	if (
		_phase2_active
		and not _phase2_player_damaged
		and not _double_points_spawned
		and _phase2_initial_boss_health > 0.0
		and current <= _phase2_initial_boss_health * 0.5
		and not _ended
	):
		_spawn_double_points()


func _on_boss_phase_changed(phase_number: int) -> void:
	if phase_number != 2:
		return
	_phase2_active = true
	_phase2_player_damaged = false
	_phase2_initial_boss_health = boss.max_health


func _on_player_health_changed(current_health: int, _maximum_health: int) -> void:
	if _phase2_active and current_health < _last_player_health:
		_phase2_player_damaged = true
	_last_player_health = current_health
	if current_health == 2 and _extra_heart_spawns < max_extra_heart_spawns and not _ended:
		_spawn_extra_heart()


func _spawn_extra_heart() -> void:
	var heart := EXTRA_HEART_SCENE.instantiate() as Area2D
	if heart == null:
		return
	var behind_direction := 1.0 if boss.facing_left else -1.0
	var spawn_x := clampf(
		boss.global_position.x + behind_direction * extra_heart_distance_behind_boss,
		70.0,
		1210.0
	)
	heart.collision_mask = player.collision_layer
	heart.position = Vector2(spawn_x, _arena_floor_y() - extra_heart_height_above_floor)
	add_child(heart)
	_extra_heart_spawns += 1


func _spawn_double_points() -> void:
	var item := DOUBLE_POINTS_SCENE.instantiate() as Area2D
	if item == null:
		return
	item.collision_mask = player.collision_layer
	item.position = Vector2(
		camera.global_position.x,
		_arena_floor_y() - double_points_height_above_floor
	)
	add_child(item)
	_double_points_spawned = true


func _arena_floor_y() -> float:
	var floor_collision := $Floor/CollisionShape2D as CollisionShape2D
	var floor_rectangle := floor_collision.shape as RectangleShape2D
	return floor_collision.global_position.y - floor_rectangle.size.y * floor_collision.global_scale.y * 0.5


func _on_boss_phase_transition_impact(shake_duration: float) -> void:
	camera.call("shake", shake_duration)


func _on_victory() -> void:
	if _ended:
		return
	_ended = true
	var victory := score.finish_victory(player.took_damage)
	get_node("/root/SaveManager").complete_stage(5, victory.final_score)
	player.clear_jump_buffer()
	player.finish_dash()
	player.set_physics_process(false)
	player.get_node("PowerUps").clear_effects()
	$BossHUD.hide()
	await boss.tree_exited
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_show_results.call_deferred(victory)


func _show_results(victory: ScoreSystem.Victory) -> void:
	$HUD.hide()
	var results := Results.instantiate()
	add_child(results)
	results.replay_requested.connect(_retry)
	results.continue_requested.connect(_return_to_menu)
	results.present(Leaderboard.Run.from_victory("level_5", victory), 5, "Janela de casa", true)
	results.get_node("%Continue").text = "VOLTAR AO MENU"


func _on_defeat() -> void:
	if _ended:
		return
	_ended = true
	score.finish()
	boss.stop_battle()
	$BossHUD.hide()
	%DefeatScore.text = "PONTUAÇÃO %05d" % score.get_score()
	defeat_screen.show()
	%Retry.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if defeat_screen.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _retry() -> void:
	get_tree().reload_current_scene()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU)
