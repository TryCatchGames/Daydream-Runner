extends Node2D

const Leaderboard := preload("res://Scripts/leaderboard.gd")
const PlayerController := preload("res://Scripts/player.gd")
const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")
const MENU := "res://Scenes/Menus/menu_principal.tscn"

@export_range(0, 99999, 1) var points_per_boss_hit := 25
@onready var player: PlayerController = $Player
@onready var boss: InimigoBossFinal = $ChefeFinal
@onready var camera: Camera2D = $Camera2D
@onready var score: ScoreSystem = $HUD/ScoreSystem
@onready var boss_health: ProgressBar = $BossHUD/Health
@onready var defeat_screen: Control = $Interface/Defeat

var _ended := false
var _last_boss_health := 0.0


func _ready() -> void:
	SaveManager.on_stage_started(5)
	$HUD/PortadoCarro.hide()
	var hit := ScoreSource.new()
	hit.id = &"boss_hit"
	hit.points = points_per_boss_hit
	score.sources.append(hit)
	_last_boss_health = boss.health
	_update_boss_health(boss.health, boss.max_health)
	boss.health_changed.connect(_on_boss_hit)
	boss.died.connect(_on_victory)
	boss.phase_transition_impact.connect(_on_boss_phase_transition_impact)
	player.died.connect(_on_defeat)
	%Retry.pressed.connect(_retry)
	%Menu.pressed.connect(_return_to_menu)


func _update_boss_health(current: float, maximum: float) -> void:
	boss_health.max_value = maximum
	boss_health.value = current


func _on_boss_hit(current: float, maximum: float) -> void:
	_update_boss_health(current, maximum)
	if current < _last_boss_health and not _ended:
		score.award(&"boss_hit")
	_last_boss_health = current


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
