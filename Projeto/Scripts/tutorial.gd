extends Node2D

const GameInputService := preload("res://Scripts/game_input.gd")
const Conveyor := preload("res://Scripts/esteira.gd")
const PhaseTransitionScript := preload("res://Scripts/transicao_fase.gd")
const LEVEL_2_PATH := "res://Scenes/Fases/Level_2.tscn"

enum State { MOVE_STEP, WAITING_CAR, JUMP_STEP, FINISHED }
var current_state: State = State.MOVE_STEP

@export var esteira: Conveyor
@export var player: CharacterBody2D
@export var label_tutorial: Label
@export_group("Progressão")
@export var progressao_automatica_ao_fim := false
@export_file("*.tscn") var proxima_fase := LEVEL_2_PATH

@onready var _game_input: GameInputService = get_node("/root/GameInput")

var _transicao_iniciada := false

func _ready() -> void:
	add_to_group("tutorial_manager")
	
	if player == null:
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	
	esteira.set_scrolling_enabled(false)
	if player:
		player.can_move = false
	_game_input.input_device_changed.connect(_update_prompt)
	if label_tutorial:
		_update_prompt()
		label_tutorial.visible = true

func _update_tutorial_step() -> void:
	if not _game_input.accepts_gameplay_presses():
		return
	match current_state:
		State.MOVE_STEP:
			if Input.is_action_just_pressed(&"mover_frente") or Input.is_action_just_pressed(&"mover_tras") or Input.is_key_pressed(KEY_D):
				esteira.set_scrolling_enabled(true)
				if player:
					player.can_move = true
				if label_tutorial:
					label_tutorial.visible = false
				current_state = State.WAITING_CAR

		State.JUMP_STEP:
			if Input.is_action_just_pressed(&"pular") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_SPACE):
				esteira.set_scrolling_enabled(true)
				if player:
					player.can_move = true
				if label_tutorial:
					label_tutorial.visible = false
				current_state = State.FINISHED

func _physics_process(_delta: float) -> void:
	_update_tutorial_step()
	if is_instance_valid(player):
		player.position.x = minf(player.position.x, get_viewport_rect().end.x - 90.0)
	if not progressao_automatica_ao_fim or _transicao_iniciada or current_state != State.FINISHED:
		return
	var percurso := esteira.get_node_or_null("Percurso")
	if percurso == null or not bool(percurso.get("parar_no_fim")):
		return
	if float(percurso.get("distancia")) + 0.001 < float(percurso.get("fim")):
		return
	_transicionar_para_proxima_fase()


func _transicionar_para_proxima_fase() -> void:
	if proxima_fase.is_empty() or not ResourceLoader.exists(proxima_fase):
		push_error("A cena seguinte ao tutorial não foi encontrada: %s" % proxima_fase)
		return
	_transicao_iniciada = true
	if is_instance_valid(player):
		player.clear_jump_buffer()
	var pontuacao := 0
	var sistema_score := get_node_or_null("HUD/ScoreSystem")
	if sistema_score != null and sistema_score.has_method("get_score"):
		pontuacao = int(sistema_score.call("get_score"))
	get_node("/root/SaveManager").complete_stage(1, pontuacao)
	PhaseTransitionScript.begin(get_tree(), 1, 2, proxima_fase)

func trigger_car_tutorial() -> void:
	if current_state == State.WAITING_CAR:
		current_state = State.JUMP_STEP
		esteira.set_scrolling_enabled(false)
		if player:
			player.can_move = false
		if label_tutorial:
			_update_prompt()
			label_tutorial.visible = true


func _update_prompt() -> void:
	if label_tutorial == null:
		return
	match current_state:
		State.MOVE_STEP:
			label_tutorial.text = "Analógico esquerdo ou\ndirecional para a direita" if _game_input.using_gamepad() else "Aperte D para se mover para frente"
		State.JUMP_STEP:
			var command := "A/Cruz" if _game_input.using_gamepad() else "Espaço/W"
			label_tutorial.text = "Aperte %s para pular.\nRepita no ar para o pulo duplo." % command
