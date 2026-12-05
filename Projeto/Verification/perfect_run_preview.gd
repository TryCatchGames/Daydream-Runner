extends Node
## Execute esta cena com F6. Os botões repetem ou alternam as amostras locais.

const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")
const Leaderboard := preload("res://Scripts/leaderboard.gd")

class PreviewStorage extends "res://Scripts/leaderboard_storage.gd":
	var _entries := [
		{"initials": "GUS", "score": 9750},
		{"initials": "NJA", "score": 8200},
		{"initials": "SOL", "score": 7100},
		{"initials": "KUN", "score": 5275},
		{"initials": "PEP", "score": 3900},
	]

	func load_scores() -> Dictionary:
		return {"error": OK, "entries": _entries}

	func save_scores(entries: Array, _damaged: bool) -> Error:
		_entries = entries
		return OK

var _sample := 0
var _display: CanvasLayer


func _ready() -> void:
	_show_sample()


func _show_sample() -> void:
	if is_instance_valid(_display):
		remove_child(_display)
		_display.queue_free()
	var totals := [4250, 63980, 125, 125]
	var victory := ScoreSystem.Victory.new(totals[_sample], 99999, _sample != 3)
	var run := Leaderboard.Run.from_victory("perfect_run_preview", victory)
	run._storage = PreviewStorage.new("perfect_run_preview")
	run._refresh()
	_display = Results.instantiate()
	add_child(_display)
	_display.present(run, 4, "A volta para casa", true)
	_display.get_node("%Replay").text = "REVER ANIMAÇÃO"
	_display.get_node("%Continue").text = "PRÓXIMO EXEMPLO  >"
	_display.replay_requested.connect(_show_sample.call_deferred)
	_display.continue_requested.connect(_next_sample.call_deferred)


func _next_sample() -> void:
	_sample = (_sample + 1) % 4
	_show_sample()
