extends Control

const STAGE_NAMES: Array[String] = [
	"Tutorial",
	"Ida à escola",
	"Janela da escola",
	"Volta para casa",
	"Janela de casa",
]
@onready var _entries: RichTextLabel = $CenterContainer/Panel/Content/Entries
@onready var _back: Button = $Voltar


func _ready() -> void:
	_entries.text = _format_rankings()
	_back.pressed.connect(_return_to_extras)
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_extras()


func _format_rankings() -> String:
	var sections: Array[String] = []
	for stage_index in STAGE_NAMES.size():
		var rows := SaveManager.get_ranking(stage_index + 1)
		sections.append("FASE %d  -  %s" % [stage_index + 1, STAGE_NAMES[stage_index].to_upper()])
		if rows.is_empty():
			sections.append("Ainda sem recordes")
			sections.append("")
			continue
		var formatted_rows: Array[String] = []
		for row_index in mini(rows.size(), SaveManager.RANKING_LIMIT):
			var row: Dictionary = rows[row_index]
			var initials := str(row.get("initials", ""))
			if initials.is_empty():
				initials = "---"
			formatted_rows.append("%d. %s  %06d" % [row_index + 1, initials, int(row.get("score", 0))])
		sections.append("    ".join(PackedStringArray(formatted_rows)))
		sections.append("")
	return "\n".join(sections)


func _return_to_extras() -> void:
	get_tree().change_scene_to_file("res://Scenes/Menus/extras.tscn")
