extends Node2D

const Conveyor := preload("res://Scripts/esteira.gd")
const PhaseTransitionScript := preload("res://Scripts/transicao_fase.gd")
const TutorialKeycap := preload("res://Scripts/tutorial_keycap.gd")
const LEVEL_2_PATH := "res://Scenes/Fases/Level_2.tscn"

enum State { MOVE_STEP, WAITING_CAR, JUMP_STEP, FIRST_JUMP_STEP, DOUBLE_JUMP_STEP, SECOND_JUMP_STEP, DASH_STEP, DASH_INFO, FINISHED }
var current_state: State = State.MOVE_STEP

signal movement_tutorial_completed

const ACOES_TUTORIAL_TECLADO := [&"mover_direita", &"pular", &"dash", &"attack"]

@export var esteira: Conveyor
@export var player: CharacterBody2D
@export var label_tutorial: Control
@export var key_hints: HBoxContainer
@export var dash_info_popup: Control
@export_group("Progressão")
@export var progressao_automatica_ao_fim := false
@export_file("*.tscn") var proxima_fase := LEVEL_2_PATH

var _transicao_iniciada := false
var _teclas_pressionadas: Dictionary = {}
var _dash_explanation_closed := false
var _dash_explanation_locked := false

func _ready() -> void:
	add_to_group("tutorial_manager")
	
	if player == null:
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	
	esteira.set_scrolling_enabled(false)
	if player:
		player.can_move = false
		player.set("tutorial_right_only", true)
		player.set("tutorial_horizontal_locked", false)
	if dash_info_popup != null and dash_info_popup.has_signal("dismissed"):
		dash_info_popup.connect("dismissed", _on_dash_info_dismissed)
	if label_tutorial:
		_set_prompt("Aperte para andar à direita.", "mover_direita")
		label_tutorial.visible = true

func _input(event: InputEvent) -> void:
	if is_instance_valid(player) and player.spawn.in_progress:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	for action: StringName in ACOES_TUTORIAL_TECLADO:
		if event.is_action(action):
			_teclas_pressionadas[action] = true


func _process(_delta: float) -> void:
	match current_state:
		State.MOVE_STEP:
			if _tecla_pressionada("mover_direita"):
				esteira.set_scrolling_enabled(true)
				if player:
					player.can_move = true
				if label_tutorial:
					label_tutorial.visible = false
				if key_hints:
					key_hints.hide()
				current_state = State.WAITING_CAR

		State.JUMP_STEP:
			if _tecla_pressionada("pular"):
				current_state = State.FIRST_JUMP_STEP

		State.FIRST_JUMP_STEP:
			if player and not player.is_on_floor() and player.velocity.y >= 0.0:
				player.set("tutorial_vertical_locked", true)
				_set_prompt("No ar, aperte novamente para o pulo duplo.", "pular")
				current_state = State.DOUBLE_JUMP_STEP

		State.DOUBLE_JUMP_STEP:
			if _tecla_pressionada("pular") and player and not player.is_on_floor():
				player.call("tutorial_double_jump")
				current_state = State.SECOND_JUMP_STEP

		State.SECOND_JUMP_STEP:
			if player and not player.is_on_floor() and player.velocity.y >= 0.0:
				player.set("tutorial_vertical_locked", true)
				_set_prompt("Agora use o dash para continuar.", "dash")
				current_state = State.DASH_STEP

		State.DASH_STEP:
			if _tecla_pressionada("dash") and player:
				player.set("tutorial_vertical_locked", false)
				player.set("tutorial_horizontal_locked", false)
				player.set("tutorial_right_only", false)
				player.call("start_dash")
				if bool(player.get("dashing")):
					_dash_explanation_closed = false
					_dash_explanation_locked = false
					player.set("tutorial_input_locked", true)
					current_state = State.DASH_INFO
					if label_tutorial:
						label_tutorial.hide()
					if key_hints:
						key_hints.hide()
					if dash_info_popup != null:
						var rows: Array[Dictionary] = [{"label": "DASH", "action": &"dash"}]
						dash_info_popup.call(
							"open_popup",
							"O DASH ATRAVESSA INIMIGOS",
							"Durante o dash, você atravessa os inimigos e fica protegido dos ataques deles.",
							rows,
							true
						)
					else:
						_dash_explanation_closed = true

		State.DASH_INFO:
			if player and not bool(player.get("dashing")):
				if not _dash_explanation_locked:
					esteira.set_scrolling_enabled(false)
					player.velocity = Vector2.ZERO
					player.set("tutorial_vertical_locked", true)
					_dash_explanation_locked = true
				if _dash_explanation_closed:
					_finish_dash_tutorial()
	_teclas_pressionadas.clear()


func _on_dash_info_dismissed() -> void:
	_dash_explanation_closed = true
	if current_state == State.DASH_INFO and _dash_explanation_locked:
		_finish_dash_tutorial()


func _finish_dash_tutorial() -> void:
	if player:
		player.set("tutorial_input_locked", false)
		player.set("tutorial_vertical_locked", false)
		player.set("tutorial_horizontal_locked", false)
		player.set("tutorial_right_only", false)
		player.can_move = true
		player.velocity = Vector2.ZERO
	esteira.set_scrolling_enabled(true)
	current_state = State.FINISHED
	movement_tutorial_completed.emit()

func _physics_process(_delta: float) -> void:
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
			player.can_move = true
			player.set("tutorial_right_only", false)
			player.set("tutorial_horizontal_locked", true)
			player.set("tutorial_vertical_locked", false)
		_set_prompt("Aperte para pular.", "pular")


func _tecla_pressionada(action: StringName) -> bool:
	return bool(_teclas_pressionadas.get(action, false))


func _set_prompt(message: String, action: StringName) -> void:
	if label_tutorial:
		label_tutorial.set("text", message)
		label_tutorial.visible = true
	if not key_hints:
		return
	for child in key_hints.get_children():
		child.queue_free()
	var key_labels := TutorialKeycap.get_action_key_labels(action)
	for index in key_labels.size():
		if index > 0:
			var separator := Label.new()
			separator.text = "/"
			separator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			separator.add_theme_font_override("font", TutorialKeycap.FONT)
			separator.add_theme_font_size_override("font_size", 13)
			separator.add_theme_color_override("font_color", Color("f5f0e7"))
			key_hints.add_child(separator)
		var key_label: String = key_labels[index]
		key_hints.add_child(TutorialKeycap.create(key_label))
	key_hints.show()
