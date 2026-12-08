extends Node2D

const STAGE_FOUR := "res://Scenes/Fases/Level_4.tscn"
const MAIN_MENU := "res://Scenes/Menus/menu_principal.tscn"
const TRANSITION_SCRIPT: Script = preload("res://Scripts/transicao_fase.gd")
const SHURIKEN_PICKUP_SCENE: PackedScene = preload("res://Scenes/Outros/shuriken_pickup.tscn")
const KATANA_PICKUP_SCENE: PackedScene = preload("res://Scenes/Outros/katana_pickup.tscn")
const Leaderboard := preload("res://Scripts/leaderboard.gd")
const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")

@export_group("Limites da arena")
@export_range(0.0, 200.0, 1.0) var arena_left_limit := 30.0
@export_range(1080.0, 1280.0, 1.0) var arena_right_limit := 1250.0
@export_range(450.0, 700.0, 1.0) var floor_height := 615.0

@export_group("Pontuação da batalha")
@export_range(0, 99999, 1) var points_per_boss_hit := 25
@export_range(0, 99999, 1) var points_for_victory := 500

@export_group("Progressão")
@export_file("*.tscn") var next_stage_path := STAGE_FOUR

@onready var player: CharacterBody2D = $Player
@onready var boss: Boss1 = $Boss1
@onready var camera: Camera2D = $Camera2D
@onready var floor_body: StaticBody2D = $Arena/Floor
@onready var floor_shape: CollisionShape2D = $Arena/Floor/CollisionShape2D
@onready var left_wall: StaticBody2D = $Arena/WallLeft
@onready var right_wall: StaticBody2D = $Arena/WallRight
@onready var left_wall_shape: CollisionShape2D = $Arena/WallLeft/CollisionShape2D
@onready var right_wall_shape: CollisionShape2D = $Arena/WallRight/CollisionShape2D
@onready var score_system: ScoreSystem = $HUD/ScoreSystem
@onready var boss_health_bar: ProgressBar = $BossHUD/BossHealth
@onready var boss_health_text: Label = $BossHUD/BossHealthText
@onready var intro_label: Label = $Interface/Intro
@onready var kunai_warning: PanelContainer = $Interface/KunaiWarning
@onready var end_overlay: ColorRect = $Interface/EndOverlay
@onready var end_title: Label = $Interface/EndOverlay/Center/Panel/Content/Title
@onready var end_message: Label = $Interface/EndOverlay/Center/Panel/Content/Message
@onready var victory_score := $Interface/EndOverlay/Center/Panel/Content/ScoreReveal
@onready var continue_button: Button = $Interface/EndOverlay/Center/Panel/Content/Continue
@onready var retry_button: Button = $Interface/EndOverlay/Center/Panel/Content/Retry
@onready var menu_button: Button = $Interface/EndOverlay/Center/Panel/Content/Menu

var ended := false
var last_boss_health := 20.0
var _leaving_victory := false
var _boss_death_sequence_started := false
var _victory_collected := false
var _pending_victory: ScoreSystem.Victory
var _victory_results_shown := false
var _kunai_warning_tween: Tween


func _ready() -> void:
	SaveManager.on_stage_started(3)
	_configure_arena()
	camera.position = Vector2(640.0, 360.0)
	camera.zoom = Vector2.ONE
	camera.enabled = true
	player.set("tem_esteira", false)
	$HUD/PortadoCarro.hide()

	last_boss_health = boss.health
	boss_health_bar.max_value = boss.max_health
	boss_health_bar.value = boss.health
	_update_boss_health_text(boss.health, boss.max_health)
	boss.health_changed.connect(_on_boss_health_changed)
	boss.died.connect(_on_boss_died)
	player.connect("died", Callable(self, "_on_player_died"))
	player.connect("attack_without_katana", _show_kunai_warning)
	retry_button.pressed.connect(_retry)
	menu_button.pressed.connect(_return_to_menu)
	_add_battle_score_sources()
	_spawn_katana_pickup()
	_intro_sequence()


func _configure_arena() -> void:
	var wall_shape := left_wall_shape.shape as RectangleShape2D
	var right_shape := right_wall_shape.shape as RectangleShape2D
	var ground_rectangle := floor_shape.shape as RectangleShape2D
	if wall_shape != null:
		left_wall.position = Vector2(arena_left_limit - wall_shape.size.x * 0.5, 360.0)
		left_wall_shape.position = Vector2.ZERO
	if right_shape != null:
		right_wall.position = Vector2(arena_right_limit + right_shape.size.x * 0.5, 360.0)
		right_wall_shape.position = Vector2.ZERO
	if ground_rectangle != null:
		floor_body.position = Vector2(640.0, floor_height + ground_rectangle.size.y * 0.5)
		floor_shape.position = Vector2.ZERO
	$Backdrop/FloorVisual.position.y = floor_height


func _add_battle_score_sources() -> void:
	_add_score_source(&"boss_hit", points_per_boss_hit)
	_add_score_source(&"boss_defeated", points_for_victory)


func _add_score_source(source_id: StringName, points: int) -> void:
	var source := ScoreSource.new()
	source.id = source_id
	source.points = points
	score_system.sources.append(source)


func _intro_sequence() -> void:
	intro_label.modulate.a = 0.0
	intro_label.show()
	var tween := create_tween()
	tween.tween_property(intro_label, "modulate:a", 1.0, 0.35)
	tween.tween_interval(1.8)
	tween.tween_property(intro_label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(intro_label.hide)


func _spawn_katana_pickup() -> void:
	var pickup := KATANA_PICKUP_SCENE.instantiate() as Area2D
	if pickup == null:
		push_error("N\u00e3o foi poss\u00edvel criar a katana da Fase 3.")
		return
	add_child(pickup)
	pickup.global_position = Vector2(
		minf(boss.global_position.x + 185.0, arena_right_limit - 70.0),
		floor_height
	)
	pickup.connect("collected", _on_katana_collected, CONNECT_DEFERRED)


func _on_katana_collected(collector: Node2D) -> void:
	if collector != player or ended or not is_instance_valid(player):
		return
	player.call("unlock_katana")
	if is_instance_valid(_kunai_warning_tween):
		_kunai_warning_tween.kill()
	kunai_warning.hide()


func _show_kunai_warning() -> void:
	if ended or not is_instance_valid(kunai_warning):
		return
	if is_instance_valid(_kunai_warning_tween):
		_kunai_warning_tween.kill()
	kunai_warning.modulate.a = 1.0
	kunai_warning.show()
	_kunai_warning_tween = create_tween()
	_kunai_warning_tween.tween_interval(1.8)
	_kunai_warning_tween.tween_property(kunai_warning, "modulate:a", 0.0, 0.3)
	_kunai_warning_tween.tween_callback(kunai_warning.hide)


func _on_boss_health_changed(current_health: float, maximum_health: float) -> void:
	boss_health_bar.max_value = maximum_health
	boss_health_bar.value = current_health
	_update_boss_health_text(current_health, maximum_health)
	if current_health < last_boss_health and not ended:
		score_system.award(&"boss_hit")
	last_boss_health = current_health


func _update_boss_health_text(current_health: float, maximum_health: float) -> void:
	boss_health_text.text = "BOSS1   %s / %s" % [
		_format_health(current_health),
		_format_health(maximum_health),
	]


func _format_health(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return "%02d" % roundi(value)
	return "%.1f" % value


func _on_player_died() -> void:
	if ended or _boss_death_sequence_started:
		return
	ended = true
	kunai_warning.hide()
	_stop_battle()
	score_system.finish()
	end_title.text = "FIM DE JOGO"
	end_message.text = "PONTUAÇÃO %05d" % score_system.get_score()
	retry_button.show()
	end_overlay.show()
	retry_button.grab_focus()


func _on_boss_died() -> void:
	if ended or _boss_death_sequence_started:
		return
	_boss_death_sequence_started = true
	score_system.award(&"boss_defeated")
	_pending_victory = score_system.finish_victory(player.took_damage)
	var boss_death_position := boss.global_position
	player.call("lock_for_victory_sequence")
	intro_label.hide()
	kunai_warning.hide()
	_clear_spells()
	boss_health_bar.get_parent().hide()
	await _throw_player_to_arena_corner()
	if is_instance_valid(boss) and boss.is_inside_tree():
		await boss.tree_exited
	if _leaving_victory or not is_inside_tree() or is_queued_for_deletion():
		return
	var pickup := SHURIKEN_PICKUP_SCENE.instantiate()
	if pickup == null:
		push_error("Não foi possível criar a shuriken de recompensa da Fase 3.")
		return
	add_child(pickup)
	pickup.global_position = Vector2(boss_death_position.x, floor_height - 30.0)
	pickup.connect("collected", _on_shuriken_collected, CONNECT_DEFERRED)
	player.call("unlock_after_victory_sequence")


func _throw_player_to_arena_corner() -> void:
	var push_direction := signf(player.global_position.x - boss.global_position.x)
	if is_zero_approx(push_direction):
		push_direction = -1.0 if bool(boss.get("facing_left")) else 1.0
	var target_x := arena_left_limit + 45.0 if push_direction < 0.0 else arena_right_limit - 45.0
	var start_position := player.global_position
	var target_position := Vector2(target_x, floor_height)
	var distance := start_position.distance_to(target_position)
	var duration := clampf(distance / 1100.0, 0.35, 0.8)
	var sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null:
		sprite.flip_h = push_direction < 0.0
		sprite.rotation = 0.0
		player.call("update_collision")
		player.call("update_sprite_offset")
	var launch := func(progress: float) -> void:
		if not is_instance_valid(player):
			return
		player.global_position = start_position.lerp(target_position, progress)
		player.global_position.y -= sin(progress * PI) * 125.0
		if is_instance_valid(sprite):
			sprite.rotation = sin(progress * PI) * 0.22 * push_direction
	var tween := create_tween()
	tween.tween_method(launch, 0.0, 1.0, duration)
	await tween.finished
	if is_instance_valid(player):
		player.global_position = target_position
		if is_instance_valid(sprite):
			sprite.rotation = 0.0
			sprite.play("Idle")


func _on_shuriken_collected(_collector: Node2D) -> void:
	if _victory_collected or ended or _pending_victory == null:
		return
	_victory_collected = true
	ended = true
	player.call("lock_for_victory_sequence", false)
	SaveManager.complete_stage(3, _pending_victory.final_score)
	_show_victory(_pending_victory)


func _show_victory(victory: ScoreSystem.Victory) -> void:
	end_title.text = "VITÓRIA!"
	end_message.text = "SHURIKEN OBTIDA\nPONTUAÇÃO %05d" % victory.final_score
	continue_button.show()
	menu_button.show()
	if victory.perfect_run:
		end_message.text = "SHURIKEN OBTIDA"
		$HUD.hide()
		var card := end_overlay.get_node("Center/Panel") as PanelContainer
		var style := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		style.content_margin_left = 25
		style.content_margin_right = 25
		style.content_margin_top = 22
		style.content_margin_bottom = 22
		card.add_theme_stylebox_override("panel", style)
		victory_score.show()
	retry_button.hide()
	end_overlay.show()
	continue_button.pressed.connect(_show_victory_results.bind(victory))
	if victory.perfect_run:
		victory_score.present(victory.final_score, victory, 0.23)
	continue_button.grab_focus()
	await get_tree().create_timer(0.55, false).timeout
	if _victory_results_shown or not is_inside_tree() or is_queued_for_deletion():
		return
	if victory_score.is_animating():
		await victory_score.celebration_finished
	_show_victory_results(victory)


func _show_victory_results(victory: ScoreSystem.Victory) -> void:
	if _victory_results_shown or not is_inside_tree() or is_queued_for_deletion():
		return
	_victory_results_shown = true
	end_overlay.hide()
	$HUD.hide()
	var results := Results.instantiate()
	add_child(results)
	results.replay_requested.connect(_retry)
	results.continue_requested.connect(_continue_after_victory)
	results.present(Leaderboard.Run.from_victory("level_3", victory), 3, "Janela da escola", true)


func _continue_after_victory() -> void:
	if _leaving_victory:
		return
	_leaving_victory = true
	var destination := next_stage_path
	if destination.is_empty() or not ResourceLoader.exists(destination):
		destination = MAIN_MENU
	TRANSITION_SCRIPT.begin.call_deferred(get_tree(), 3, 4, destination)


func _unhandled_input(event: InputEvent) -> void:
	if end_overlay.visible and menu_button.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _stop_battle() -> void:
	player.set_physics_process(false)
	boss.call("stop_battle")
	_clear_spells()


func _clear_spells() -> void:
	for spell in get_tree().get_nodes_in_group("boss_spell"):
		spell.queue_free()


func _retry() -> void:
	get_tree().reload_current_scene()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)
