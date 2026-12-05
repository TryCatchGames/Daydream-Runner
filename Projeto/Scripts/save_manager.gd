extends Node

signal active_slot_changed(slot_id: int)

const TOTAL_STAGES := 5
const SLOT_COUNT := 3
const RANKING_LIMIT := 5
# Maior inteiro da faixa em que números JSON de dupla precisão são seguros.
const MAX_SAFE_JSON_INTEGER := 9007199254740991
const SLOT_PATH_FORMAT := "user://save_slot_%d.json"
const GLOBAL_RANKING_PATH := "user://global_ranking.json"
const LEGACY_PROGRESS_PATH := "user://daydream_runner_progress.cfg"

var active_slot_id := 0
var highest_unlocked_stage := 1
var completed_stages: Array[int] = []
var stage_scores: Dictionary = {}
var shuriken_unlocked := false
var last_completed_stage := 0
var last_completed_score := 0

var _active_slot_data: Dictionary = {}
var _stage_rankings: Dictionary = {}
var _ranking_load_error: Error = OK
var _last_submission_stage := 0
var _last_submission_score := -1
var _last_submission_entry_id := ""


func _ready() -> void:
	_stage_rankings = _empty_rankings()
	_load_global_ranking()
	_migrate_legacy_progress()
	_clear_active_slot_state()


func select_slot(slot_id: int) -> bool:
	if not _valid_slot_id(slot_id):
		return false
	active_slot_id = slot_id
	_active_slot_data = get_slot_data(slot_id)
	_sync_compatibility_state()
	active_slot_changed.emit(active_slot_id)
	return true


func clear_active_slot() -> void:
	active_slot_id = 0
	_clear_active_slot_state()
	active_slot_changed.emit(0)


func get_slot_data(slot_id: int) -> Dictionary:
	if not _valid_slot_id(slot_id):
		return _default_slot_data(slot_id)
	var path := SLOT_PATH_FORMAT % slot_id
	if not FileAccess.file_exists(path):
		return _default_slot_data(slot_id)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Não foi possível ler o slot %d." % slot_id)
		return _default_slot_data(slot_id)
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not parser.data is Dictionary:
		push_warning("O arquivo do slot %d está inválido; ele será tratado como vazio." % slot_id)
		return _default_slot_data(slot_id)
	var raw: Dictionary = parser.data
	if int(raw.get("slot_id", -1)) != slot_id:
		push_warning("O arquivo não pertence ao slot %d; ele será tratado como vazio." % slot_id)
		return _default_slot_data(slot_id)
	if not bool(raw.get("has_data", false)):
		return _default_slot_data(slot_id)
	var maximum := clampi(int(raw.get("max_unlocked_stage", 1)), 1, TOTAL_STAGES)
	var current := clampi(int(raw.get("current_stage", 1)), 1, TOTAL_STAGES)
	maximum = maxi(maximum, current)
	return {
		"slot_id": slot_id,
		"has_data": true,
		"current_stage": current,
		"max_unlocked_stage": maximum,
		"completed_game": bool(raw.get("completed_game", false)),
		"last_played": str(raw.get("last_played", "")),
	}


func slot_has_data(slot_id: int) -> bool:
	return bool(get_slot_data(slot_id).get("has_data", false))


func delete_slot(slot_id: int) -> Error:
	if not _valid_slot_id(slot_id):
		return ERR_INVALID_PARAMETER
	var path := SLOT_PATH_FORMAT % slot_id
	if FileAccess.file_exists(path):
		var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != OK:
			return error
	if active_slot_id == slot_id:
		clear_active_slot()
	return OK


func on_stage_started(stage_number: int) -> Error:
	if active_slot_id == 0:
		return OK
	if stage_number < 1 or stage_number > TOTAL_STAGES:
		return ERR_INVALID_PARAMETER
	var data := get_slot_data(active_slot_id)
	data["has_data"] = true
	data["current_stage"] = stage_number
	data["max_unlocked_stage"] = maxi(int(data["max_unlocked_stage"]), stage_number)
	data["last_played"] = _current_timestamp()
	var error := _save_slot_data(active_slot_id, data)
	if error == OK:
		_active_slot_data = data
		_sync_compatibility_state()
	else:
		push_error("Não foi possível salvar o início da Fase %d: %s" % [stage_number, error_string(error)])
	return error


func on_stage_completed(stage_number: int, stage_score: int) -> void:
	var safe_stage := clampi(stage_number, 1, TOTAL_STAGES)
	var safe_score := maxi(stage_score, 0)
	last_completed_stage = safe_stage
	last_completed_score = safe_score
	if active_slot_id > 0:
		var data := get_slot_data(active_slot_id)
		data["has_data"] = true
		data["max_unlocked_stage"] = maxi(
			int(data["max_unlocked_stage"]), mini(safe_stage + 1, TOTAL_STAGES)
		)
		data["current_stage"] = mini(safe_stage + 1, TOTAL_STAGES)
		if safe_stage == TOTAL_STAGES:
			data["completed_game"] = true
		data["last_played"] = _current_timestamp()
		var error := _save_slot_data(active_slot_id, data)
		if error == OK:
			_active_slot_data = data
			_sync_compatibility_state()
		else:
			push_error("Não foi possível salvar o slot %d: %s" % [active_slot_id, error_string(error)])
	last_completed_stage = safe_stage
	last_completed_score = safe_score
	submit_stage_score(safe_stage, safe_score)


## Compatibilidade com as chamadas de conclusão que já existem nas fases.
func complete_stage(stage: int, score: int) -> void:
	on_stage_completed(stage, score)


func is_stage_unlocked(stage_number: int) -> bool:
	return stage_number >= 1 and stage_number <= highest_unlocked_stage


func get_stage_score(stage_number: int) -> int:
	return int(stage_scores.get(stage_number, 0))


func get_ranking(stage_number: int) -> Array:
	if stage_number < 1 or stage_number > TOTAL_STAGES:
		return []
	return (_stage_rankings.get(str(stage_number), []) as Array).duplicate(true)


func get_ranking_load_error() -> Error:
	return _ranking_load_error


func get_last_submission_entry_id(stage_number: int, score: int) -> String:
	if stage_number != _last_submission_stage or score != _last_submission_score:
		return ""
	return _last_submission_entry_id


func submit_stage_score(stage_number: int, stage_score: int) -> String:
	_last_submission_stage = stage_number
	_last_submission_score = maxi(stage_score, 0)
	_last_submission_entry_id = ""
	if stage_number < 1 or stage_number > TOTAL_STAGES:
		return ""
	var rows := get_ranking(stage_number)
	var insertion_index := 0
	while insertion_index < rows.size():
		if int(rows[insertion_index].get("score", 0)) < _last_submission_score:
			break
		insertion_index += 1
	if insertion_index >= RANKING_LIMIT:
		return ""
	var entry_id := "%d-%d-%d" % [Time.get_ticks_usec(), randi(), active_slot_id]
	var entry := {
		"entry_id": entry_id,
		"initials": "",
		"score": _last_submission_score,
		"slot_id": active_slot_id,
		"date": _current_timestamp(),
	}
	rows.insert(insertion_index, entry)
	if rows.size() > RANKING_LIMIT:
		rows.resize(RANKING_LIMIT)
	var error := _save_stage_ranking(stage_number, rows)
	if error != OK:
		push_error("Não foi possível salvar o ranking global: %s" % error_string(error))
		return ""
	_last_submission_entry_id = entry_id
	return entry_id


func register_ranking_initials(stage_number: int, entry_id: String, initials: String) -> Error:
	if not _valid_initials(initials):
		return ERR_INVALID_PARAMETER
	var rows := get_ranking(stage_number)
	for index in rows.size():
		var row: Dictionary = rows[index]
		if str(row.get("entry_id", "")) == entry_id:
			row["initials"] = initials
			rows[index] = row
			return _save_stage_ranking(stage_number, rows)
	return ERR_DOES_NOT_EXIST


func replace_ranking(stage_number: int, rows: Array) -> Error:
	if stage_number < 1 or stage_number > TOTAL_STAGES:
		return ERR_INVALID_PARAMETER
	var valid_rows: Array = []
	for raw: Variant in rows:
		if not _valid_ranking_entry(raw):
			return ERR_INVALID_DATA
		valid_rows.append(raw.duplicate(true))
	valid_rows = _sort_ranking_rows(valid_rows)
	if valid_rows.size() > RANKING_LIMIT:
		valid_rows.resize(RANKING_LIMIT)
	return _save_stage_ranking(stage_number, valid_rows)


func _valid_slot_id(slot_id: int) -> bool:
	return slot_id >= 1 and slot_id <= SLOT_COUNT


func _default_slot_data(slot_id: int) -> Dictionary:
	return {
		"slot_id": slot_id,
		"has_data": false,
		"current_stage": 1,
		"max_unlocked_stage": 1,
		"completed_game": false,
		"last_played": "",
	}


func _save_slot_data(slot_id: int, data: Dictionary) -> Error:
	if not _valid_slot_id(slot_id):
		return ERR_INVALID_PARAMETER
	var normalized := _default_slot_data(slot_id)
	normalized["has_data"] = bool(data.get("has_data", false))
	normalized["current_stage"] = clampi(int(data.get("current_stage", 1)), 1, TOTAL_STAGES)
	normalized["max_unlocked_stage"] = clampi(
		int(data.get("max_unlocked_stage", 1)), 1, TOTAL_STAGES
	)
	normalized["completed_game"] = bool(data.get("completed_game", false))
	normalized["last_played"] = str(data.get("last_played", ""))
	return _write_json(SLOT_PATH_FORMAT % slot_id, normalized)


func _clear_active_slot_state() -> void:
	_active_slot_data = _default_slot_data(0)
	highest_unlocked_stage = 1
	completed_stages.clear()
	stage_scores.clear()
	shuriken_unlocked = false
	last_completed_stage = 0
	last_completed_score = 0


func _sync_compatibility_state() -> void:
	highest_unlocked_stage = int(_active_slot_data.get("max_unlocked_stage", 1))
	completed_stages.clear()
	for stage_number in range(1, highest_unlocked_stage):
		completed_stages.append(stage_number)
	if bool(_active_slot_data.get("completed_game", false)):
		if not completed_stages.has(TOTAL_STAGES):
			completed_stages.append(TOTAL_STAGES)
	shuriken_unlocked = completed_stages.has(3) or bool(_active_slot_data.get("completed_game", false))
	stage_scores.clear()
	last_completed_stage = 0
	last_completed_score = 0


func _load_global_ranking() -> void:
	if not FileAccess.file_exists(GLOBAL_RANKING_PATH):
		_migrate_legacy_rankings()
		return
	var file := FileAccess.open(GLOBAL_RANKING_PATH, FileAccess.READ)
	if file == null:
		_ranking_load_error = ERR_CANT_OPEN
		return
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK or not parser.data is Dictionary:
		_ranking_load_error = ERR_PARSE_ERROR
		push_warning("O ranking global está inválido; os próximos dados válidos criarão uma cópia de segurança.")
		return
	var raw: Dictionary = parser.data
	var rankings: Variant = raw.get("stage_rankings", {})
	if not rankings is Dictionary:
		_ranking_load_error = ERR_FILE_CORRUPT
		return
	for stage_number in range(1, TOTAL_STAGES + 1):
		var stage_rows: Variant = rankings.get(str(stage_number), [])
		if not stage_rows is Array:
			_ranking_load_error = ERR_FILE_CORRUPT
			continue
		var valid_rows: Array = []
		for row: Variant in stage_rows:
			if row is Dictionary:
				var score: Variant = row.get("score")
				if (
					score is float and is_finite(score)
					and score >= 0.0 and score <= MAX_SAFE_JSON_INTEGER
					and score == floorf(score)
				):
					row["score"] = int(score)
			if not _valid_ranking_entry(row):
				_ranking_load_error = ERR_FILE_CORRUPT
				continue
			valid_rows.append(row.duplicate(true))
		valid_rows = _sort_ranking_rows(valid_rows)
		if valid_rows.size() > RANKING_LIMIT:
			valid_rows.resize(RANKING_LIMIT)
		_stage_rankings[str(stage_number)] = valid_rows


func _migrate_legacy_rankings() -> void:
	var migrated_files: Array[String] = []
	for stage_number in range(1, TOTAL_STAGES + 1):
		var path := "user://high_scores_level_%d.cfg" % stage_number
		if not FileAccess.file_exists(path):
			continue
		var config := ConfigFile.new()
		var error := config.load(path)
		if error != OK:
			continue
		var raw: Variant = config.get_value("leaderboard", "entries", [])
		if not raw is Array:
			continue
		var rows: Array = []
		for row: Variant in raw:
			if not _valid_ranking_entry(row):
				continue
			var migrated_row: Dictionary = row.duplicate(true)
			migrated_row["slot_id"] = 0
			migrated_row["date"] = ""
			rows.append(migrated_row)
		rows = _sort_ranking_rows(rows)
		if rows.size() > RANKING_LIMIT:
			rows.resize(RANKING_LIMIT)
		_stage_rankings[str(stage_number)] = rows
		migrated_files.append(path)
	if migrated_files.is_empty():
		return
	if _save_global_ranking(_stage_rankings) != OK:
		return
	for path in migrated_files:
		var absolute_path := ProjectSettings.globalize_path(path)
		var migrated_path := absolute_path + ".migrated"
		if not FileAccess.file_exists(migrated_path):
			DirAccess.rename_absolute(absolute_path, migrated_path)


func _migrate_legacy_progress() -> void:
	if FileAccess.file_exists(SLOT_PATH_FORMAT % 1):
		return
	if not FileAccess.file_exists(LEGACY_PROGRESS_PATH):
		return
	var config := ConfigFile.new()
	if config.load(LEGACY_PROGRESS_PATH) != OK:
		return
	var completed: Array[int] = []
	var saved_completed: Variant = config.get_value("progress", "completed_stages", [])
	if saved_completed is Array:
		for value: Variant in saved_completed:
			var stage_number := int(value)
			if stage_number >= 1 and stage_number <= TOTAL_STAGES and not completed.has(stage_number):
				completed.append(stage_number)
	completed.sort()
	var maximum := clampi(int(config.get_value("progress", "highest_unlocked_stage", 1)), 1, TOTAL_STAGES)
	for stage_number in completed:
		maximum = maxi(maximum, mini(stage_number + 1, TOTAL_STAGES))
	var last_stage := clampi(int(config.get_value("progress", "last_completed_stage", 0)), 0, TOTAL_STAGES)
	var current := clampi(last_stage + 1 if last_stage > 0 else maximum, 1, TOTAL_STAGES)
	var data := {
		"slot_id": 1,
		"has_data": true,
		"current_stage": current,
		"max_unlocked_stage": maximum,
		"completed_game": completed.has(TOTAL_STAGES),
		"last_played": _current_timestamp(),
	}
	if _save_slot_data(1, data) == OK:
		var old_path := ProjectSettings.globalize_path(LEGACY_PROGRESS_PATH)
		var migrated_path := old_path + ".migrated"
		if not FileAccess.file_exists(migrated_path):
			DirAccess.rename_absolute(old_path, migrated_path)


func _empty_rankings() -> Dictionary:
	var result := {}
	for stage_number in range(1, TOTAL_STAGES + 1):
		result[str(stage_number)] = []
	return result


func _sort_ranking_rows(rows: Array) -> Array:
	var sorted: Array = []
	for row: Variant in rows:
		var index := 0
		while index < sorted.size() and int(sorted[index].get("score", 0)) >= int(row.get("score", 0)):
			index += 1
		sorted.insert(index, row)
	return sorted


func _valid_ranking_entry(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var initials: Variant = raw.get("initials", "")
	var score: Variant = raw.get("score", -1)
	return (
		initials is String
		and (initials.is_empty() or _valid_initials(initials))
		and score is int
		and score >= 0
	)


func _valid_initials(initials: String) -> bool:
	if initials.length() != 3:
		return false
	for index in initials.length():
		var code := initials.unicode_at(index)
		if not ((code >= 65 and code <= 90) or (code >= 97 and code <= 122)):
			return false
	return true


func _save_stage_ranking(stage_number: int, rows: Array) -> Error:
	var rankings := _stage_rankings.duplicate()
	rankings[str(stage_number)] = rows
	var error := _save_global_ranking(rankings)
	if error == OK:
		_stage_rankings = rankings
	return error


func _save_global_ranking(rankings: Dictionary) -> Error:
	var data := {"version": 1, "stage_rankings": rankings}
	var path := ProjectSettings.globalize_path(GLOBAL_RANKING_PATH)
	if _ranking_load_error != OK and FileAccess.file_exists(path):
		var backup_base := path + ".corrupt"
		var corrupt_path := backup_base
		var suffix := 1
		while FileAccess.file_exists(corrupt_path):
			corrupt_path = "%s.%d" % [backup_base, suffix]
			suffix += 1
		var backup_error := DirAccess.copy_absolute(path, corrupt_path)
		if backup_error != OK:
			return backup_error
		var source_hash := FileAccess.get_sha256(path)
		if source_hash.is_empty() or source_hash != FileAccess.get_sha256(corrupt_path):
			return ERR_FILE_CORRUPT
	var error := _write_json(GLOBAL_RANKING_PATH, data)
	if error == OK:
		_ranking_load_error = OK
	return error


func _write_json(user_path: String, data: Dictionary) -> Error:
	var destination := ProjectSettings.globalize_path(user_path)
	var temporary := "%s.%d.tmp" % [destination, Time.get_ticks_usec()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()
	var backup := destination + ".bak"
	var had_destination := FileAccess.file_exists(destination)
	if had_destination:
		if FileAccess.file_exists(backup):
			backup = temporary + ".bak"
		var backup_error := DirAccess.rename_absolute(destination, backup)
		if backup_error != OK:
			DirAccess.remove_absolute(temporary)
			return backup_error
	var error := DirAccess.rename_absolute(temporary, destination)
	if error != OK:
		if had_destination and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, destination)
		DirAccess.remove_absolute(temporary)
		return error
	if had_destination and FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return OK


func _current_timestamp() -> String:
	return Time.get_datetime_string_from_system(false, true)
