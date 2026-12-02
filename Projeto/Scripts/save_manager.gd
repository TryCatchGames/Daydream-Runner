extends Node

const SAVE_PATH := "user://daydream_runner_progress.cfg"

var highest_unlocked_stage := 1
var completed_stages: Array[int] = []
var stage_scores: Dictionary = {}
var shuriken_unlocked := false
var last_completed_stage := 0
var last_completed_score := 0


func _ready() -> void:
	_load_progress()


func complete_stage(stage: int, score: int) -> void:
	var safe_stage := clampi(stage, 1, 5)
	var safe_score := maxi(score, 0)
	if not completed_stages.has(safe_stage):
		completed_stages.append(safe_stage)
	completed_stages.sort()
	highest_unlocked_stage = maxi(highest_unlocked_stage, mini(safe_stage + 1, 5))
	stage_scores[safe_stage] = safe_score
	last_completed_stage = safe_stage
	last_completed_score = safe_score
	if safe_stage >= 3:
		shuriken_unlocked = true
	_save_progress()


func is_stage_unlocked(stage: int) -> bool:
	return stage >= 1 and stage <= highest_unlocked_stage


func get_stage_score(stage: int) -> int:
	return int(stage_scores.get(stage, 0))


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return

	highest_unlocked_stage = clampi(
		int(config.get_value("progress", "highest_unlocked_stage", 1)),
		1,
		5
	)
	shuriken_unlocked = bool(config.get_value("rewards", "shuriken_unlocked", false))
	var saved_completed: Variant = config.get_value("progress", "completed_stages", [])
	if saved_completed is Array:
		for saved_stage in saved_completed:
			var valid_stage := int(saved_stage)
			if valid_stage >= 1 and valid_stage <= 5 and not completed_stages.has(valid_stage):
				completed_stages.append(valid_stage)
	completed_stages.sort()
	var saved_scores: Variant = config.get_value("scores", "stages", {})
	if saved_scores is Dictionary:
		stage_scores = saved_scores
	last_completed_stage = int(config.get_value("progress", "last_completed_stage", 0))
	last_completed_score = int(config.get_value("progress", "last_completed_score", 0))


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "highest_unlocked_stage", highest_unlocked_stage)
	config.set_value("progress", "completed_stages", completed_stages)
	config.set_value("progress", "last_completed_stage", last_completed_stage)
	config.set_value("progress", "last_completed_score", last_completed_score)
	config.set_value("scores", "stages", stage_scores)
	config.set_value("rewards", "shuriken_unlocked", shuriken_unlocked)
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_error("Não foi possível salvar o progresso: %s" % error_string(error))
