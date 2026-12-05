extends RefCounted
## Crie uma instância de Run por vitória e reutilize-a se a tela for reaberta.

const Storage := preload("res://Scripts/leaderboard_storage.gd")
const LIMIT := 5


class Run extends RefCounted:
	var score: int
	var victory: ScoreSystem.Victory
	var entries: Array = []
	var position := 0
	var is_record := false
	var saved := false
	var load_error: Error = OK
	var _storage: Storage
	var _stage_number := 0
	var _pending_entry_id := ""

	func _init(phase_id: String, final_score: int) -> void:
		score = final_score
		_stage_number = phase_id.trim_prefix("level_").to_int()
		_storage = Storage.new(phase_id)
		_refresh()

	static func from_victory(phase_id: String, result: ScoreSystem.Victory) -> Run:
		var run := Run.new(phase_id, result.final_score)
		run.victory = result
		return run

	func register(initials: String) -> Error:
		if saved:
			return ERR_ALREADY_EXISTS
		if not LeaderboardRules.valid_initials(initials):
			return ERR_INVALID_PARAMETER
		_refresh()
		var damaged := load_error in [ERR_PARSE_ERROR, ERR_FILE_CORRUPT]
		if load_error != OK and not damaged:
			return load_error
		if position == 0:
			return ERR_UNAVAILABLE
		if not _pending_entry_id.is_empty():
			var pending_error := SaveManager.register_ranking_initials(
				_stage_number, _pending_entry_id, initials
			)
			if pending_error == OK:
				_refresh()
				saved = true
			return pending_error
		var updated := entries.duplicate()
		updated.insert(
			position - 1,
			{
				"entry_id": "%d-%d" % [Time.get_ticks_usec(), randi()],
				"initials": initials,
				"score": score,
				"slot_id": SaveManager.active_slot_id,
				"date": Time.get_datetime_string_from_system(false, true),
			}
		)
		if updated.size() > LIMIT:
			updated.resize(LIMIT)
		var error := _storage.save_scores(updated, damaged)
		if error == OK:
			entries = updated
			load_error = OK
			saved = true
		return error

	func _refresh() -> void:
		var loaded := _storage.load_scores()
		load_error = loaded.error
		entries = []
		_pending_entry_id = ""
		var raw: Variant = loaded.entries
		if load_error in [OK, ERR_PARSE_ERROR, ERR_FILE_CORRUPT]:
			if raw is Array:
				if raw.size() > LIMIT:
					load_error = ERR_FILE_CORRUPT
				for row: Variant in raw:
					if not LeaderboardRules.valid_entry(row):
						load_error = ERR_FILE_CORRUPT
						continue
					var index := _insertion_index(row.score)
					if index < entries.size():
						load_error = ERR_FILE_CORRUPT
					entries.insert(index, row)
				if entries.size() > LIMIT:
					entries.resize(LIMIT)
			else:
				load_error = ERR_FILE_CORRUPT

		position = 0
		is_record = false
		if load_error not in [OK, ERR_PARSE_ERROR, ERR_FILE_CORRUPT]:
			return
		var latest_entry_id := SaveManager.get_last_submission_entry_id(_stage_number, score)
		if not latest_entry_id.is_empty():
			for index in entries.size():
				var row: Dictionary = entries[index]
				if str(row.get("entry_id", "")) != latest_entry_id:
					continue
				position = index + 1
				is_record = index == 0
				_pending_entry_id = latest_entry_id if str(row.get("initials", "")).is_empty() else ""
				saved = _pending_entry_id.is_empty()
				return
		var ahead := _insertion_index(score)
		if ahead < LIMIT:
			position = ahead + 1
			is_record = ahead == 0

	func _insertion_index(points: int) -> int:
		var index := 0
		for row: Dictionary in entries:
			if row.score < points:
				break
			index += 1
		return index


class LeaderboardRules:
	static func valid_initials(value: String) -> bool:
		return value.length() == 3 and value == filter_initials(value)

	static func filter_initials(value: String) -> String:
		var result := ""
		for index in value.length():
			var code := value.unicode_at(index)
			if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
				result += value[index].to_upper()
		return result

	static func valid_entry(row: Variant) -> bool:
		return (row is Dictionary and row.get("initials") is String
			and (row.initials.is_empty() or valid_initials(row.initials))
			and row.get("score") is int and row.score >= 0)
