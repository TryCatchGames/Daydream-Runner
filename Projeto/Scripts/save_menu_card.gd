@tool
class_name SaveMenuCard
extends Panel

const SAVE_ICON := preload("res://Sprites/HUD/Arcade/save.png")
const EMPTY_ICON := preload("res://Sprites/HUD/Arcade/adicionar.png")
const TROPHY := preload("res://Sprites/HUD/Ranking/trofeu.tres")
const GOLD := Color("#ffd18b")
const AQUA := Color("#97e9d4")
const MUTED := Color("#a698b7")

@export_range(1, 3) var slot_number := 1:
	set(value):
		slot_number = value
		if is_node_ready():
			$SlotLabel.text = "SAVE %02d" % slot_number

@onready var primary: Button = %Select
@onready var erase: Button = %Erase
@onready var _markers: HBoxContainer = %Markers


func _ready() -> void:
	$SlotLabel.text = "SAVE %02d" % slot_number


func present(data: Dictionary) -> void:
	var occupied: bool = data.get("has_data", false)
	var completed: bool = occupied and data.get("completed_game", false)
	var current: int = data.get("current_stage", 1)
	var unlocked: int = data.get("max_unlocked_stage", 1)
	var state_color := GOLD if completed else AQUA if occupied else MUTED
	$State.text = "CONCLUÍDA" if completed else "EM ANDAMENTO" if occupied else "SLOT VAZIO"
	$State.add_theme_color_override("font_color", state_color)
	$Emblem.texture = TROPHY if completed else SAVE_ICON if occupied else EMPTY_ICON
	$GoldEdge.visible = completed
	$Progress.visible = occupied
	$EmptyHint.visible = not occupied
	$Progress/Current.text = "FASE ATUAL  %02d" % current
	$Progress/Timestamp.text = _format_timestamp(data.get("last_played", ""))
	for index in _markers.get_child_count():
		var indicator := _markers.get_child(index) as Label
		var stage := index + 1
		var color := MUTED
		var variation := &"StagePip"
		if completed:
			color = GOLD
			variation = &"CompletedStage"
		elif stage == current:
			color = AQUA
			variation = &"CurrentStage"
		elif stage <= unlocked:
			color = Color("#ead8e0")
			variation = &"UnlockedStage"
		indicator.add_theme_color_override("font_color", color)
		indicator.theme_type_variation = variation

	primary.text = "CONTINUAR" if occupied else "NOVO JOGO"
	primary.accessibility_name = "%s, Save %02d" % [primary.text, slot_number]
	erase.accessibility_name = "Apagar Save %02d" % slot_number
	erase.visible = occupied


func _format_timestamp(timestamp: String) -> String:
	var parts := timestamp.replace("T", " ").split(" ")
	if parts.size() < 2:
		return timestamp if not timestamp.is_empty() else "DATA INDISPONÍVEL"
	var date := parts[0].split("-")
	if date.size() != 3:
		return timestamp
	return "%s/%s/%s  %s" % [date[2], date[1], date[0], parts[1].left(5)]
