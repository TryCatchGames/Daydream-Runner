extends RefCounted
## Crie uma instância de Run por vitória e reutilize-a se a tela for reaberta.

const Storage := preload("res://Scripts/leaderboard_storage.gd")
const Nickname := preload("res://Scripts/leaderboard_nickname.gd")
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
	var _slot_id: int

	func _init(phase_id: String, final_score: int) -> void:
		score = final_score
		_slot_id = SaveManager.active_slot_id
		_storage = Storage.new(phase_id)
		_refresh()

	static func from_victory(phase_id: String, result: ScoreSystem.Victory) -> Run:
		var run := Run.new(phase_id, result.final_score)
		run.victory = result
		return run

	func register(initials: String) -> Error:
		if saved:
			return ERR_ALREADY_EXISTS
		if not Nickname.is_valid(initials):
			return ERR_INVALID_PARAMETER
		_refresh()
		var damaged := load_error in [ERR_PARSE_ERROR, ERR_FILE_CORRUPT]
		if load_error != OK and not damaged:
			return load_error
		if position == 0:
			return ERR_UNAVAILABLE
		var updated := entries.duplicate()
		updated.insert(
			position - 1,
			{
				"entry_id": "%d-%d" % [Time.get_ticks_usec(), randi()],
				"initials": Nickname.filter(initials),
				"score": score,
				"slot_id": _slot_id,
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
		entries = loaded.entries
		position = 0
		is_record = false
		if load_error not in [OK, ERR_PARSE_ERROR, ERR_FILE_CORRUPT]:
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
