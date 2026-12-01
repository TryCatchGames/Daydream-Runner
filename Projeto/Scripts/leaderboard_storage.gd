extends RefCounted

const SECTION := "leaderboard"
const KEY := "entries"

var _path: String


func _init(phase_id: String) -> void:
	assert(phase_id.is_valid_identifier(), "Use um identificador de fase como level_4.")
	_path = "user://high_scores_%s.cfg" % phase_id


func load_scores() -> Dictionary:
	var scores := ConfigFile.new()
	var error := scores.load(_path)
	if error == ERR_FILE_NOT_FOUND:
		return {"error": OK, "entries": []}
	if scores.has_section_key(SECTION, KEY):
		return {"error": error, "entries": scores.get_value(SECTION, KEY)}
	if error == OK:
		return {"error": ERR_FILE_CORRUPT, "entries": []}
	return {"error": error, "entries": []}


func save_scores(entries: Array, damaged: bool) -> Error:
	var config := ConfigFile.new()
	config.set_value(SECTION, KEY, entries)
	var path := ProjectSettings.globalize_path(_path)
	var suffix := "%d-%d" % [Time.get_ticks_usec(), randi()]
	var temporary := path + "." + suffix + ".tmp"
	var error := config.save(temporary)
	if error == OK and damaged:
		error = DirAccess.copy_absolute(path, path + "." + suffix + ".corrupt")
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return error
