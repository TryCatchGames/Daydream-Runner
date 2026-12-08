extends CanvasLayer

const MENU := "res://Scenes/Menus/menu_principal.tscn"

@export_range(0.0, 0.7, 0.01) var death_reveal_delay := 0.28
@export_range(0.05, 0.5, 0.01) var reveal_duration := 0.24

var _shown := false
var _leaving := false

@onready var _shade: ColorRect = $Backdrop
@onready var _panel: PanelContainer = %Panel
@onready var _retry: Button = %Retry
@onready var _menu: Button = %Menu


func _ready() -> void:
	_retry.pressed.connect(_leave.bind(true))
	_menu.pressed.connect(_leave.bind(false))


func present(score: ScoreSystem, running_stage: bool) -> void:
	if _shown:
		return
	_shown = true
	var pause_menu := get_node_or_null("../PauseMenu")
	if pause_menu != null:
		pause_menu.set_process_input(false)
	var score_label: Label = %Score
	score_label.text = score.format_score()
	score_label.add_theme_font_size_override(&"font_size", mini(26, floori(345.0 / score_label.text.length())))
	%BestCombo.visible = running_stage and score.has_dodge_combo()
	%BestCombo.text = "MELHOR COMBO  %02d" % score.get_best_combo()
	_panel.hide()
	_shade.modulate.a = 0.0
	show()
	var reveal := create_tween()
	reveal.tween_interval(death_reveal_delay)
	reveal.tween_callback(_reveal_panel)


func _reveal_panel() -> void:
	_panel.modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 0.97
	_panel.show()
	_retry.grab_focus()
	var animation := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(_shade, ^"modulate:a", 1.0, reveal_duration)
	animation.tween_property(_panel, ^"modulate:a", 1.0, reveal_duration)
	animation.tween_property(_panel, ^"scale", Vector2.ONE, reveal_duration)


func _unhandled_input(event: InputEvent) -> void:
	if visible and _panel.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave(false)


func _leave(restart: bool) -> void:
	if not _shown or _leaving or not _panel.visible:
		return
	_leaving = true
	_retry.disabled = true
	_menu.disabled = true
	var tree := get_tree()
	var error := tree.reload_current_scene() if restart else tree.change_scene_to_file(MENU)
	if error == OK:
		tree.paused = false
	else:
		_leaving = false
		_retry.disabled = false
		_menu.disabled = false
		_retry.grab_focus()
		push_error("Não foi possível sair da tela de derrota: %s" % error_string(error))
