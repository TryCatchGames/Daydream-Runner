extends RefCounted

var _stage_number := 0


func _init(phase_id: String) -> void:
	assert(phase_id.begins_with("level_"), "Use um identificador de fase como level_4.")
	_stage_number = phase_id.trim_prefix("level_").to_int()
	assert(_stage_number >= 1 and _stage_number <= 5, "A fase deve estar entre 1 e 5.")


func load_scores() -> Dictionary:
	return {
		"error": SaveManager.get_ranking_load_error(),
		"entries": SaveManager.get_ranking(_stage_number),
	}


func save_scores(entries: Array, _damaged: bool) -> Error:
	return SaveManager.replace_ranking(_stage_number, entries)
