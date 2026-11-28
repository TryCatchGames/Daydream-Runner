extends Node2D

const Conveyor := preload("res://Scripts/esteira.gd")

enum State { MOVE_STEP, WAITING_CAR, JUMP_STEP, FINISHED }
var current_state: State = State.MOVE_STEP

@export var esteira: Conveyor
@export var player: CharacterBody2D
@export var label_tutorial: Label

func _ready() -> void:
	add_to_group("tutorial_manager")
	# Permite que APENAS este nó funcione enquanto o jogo estiver em get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	if player == null:
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	
	esteira.set_scrolling_enabled(false)
	if player:
		player.can_move = false
	if label_tutorial:
		label_tutorial.text = "Aperte D para se mover para frente"
		label_tutorial.visible = true

func _process(_delta: float) -> void:
	match current_state:
		State.MOVE_STEP:
			if Input.is_action_just_pressed("mover_frente") or Input.is_key_pressed(KEY_D):
				esteira.set_scrolling_enabled(true)
				if player:
					player.can_move = true
				if label_tutorial:
					label_tutorial.visible = false
				current_state = State.WAITING_CAR

		State.JUMP_STEP:
			if Input.is_action_just_pressed("pular") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_SPACE):
				esteira.set_scrolling_enabled(true)
				if player:
					player.can_move = true
				if label_tutorial:
					label_tutorial.visible = false
				current_state = State.FINISHED

func trigger_car_tutorial() -> void:
	if current_state == State.WAITING_CAR:
		current_state = State.JUMP_STEP
		esteira.set_scrolling_enabled(false)
		if player:
			player.can_move = false
		if label_tutorial:
			label_tutorial.text = "Aperte Espaço/W para pular.\nAperte de novo no ar para o pulo duplo."
			label_tutorial.visible = true
