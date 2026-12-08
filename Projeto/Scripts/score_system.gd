class_name ScoreSystem
extends Node
## Estado local da fase. O HUD pode ser substituído sem alterar as fontes.

signal score_changed(total: int, maximum: int)
signal points_awarded(source_id: StringName, amount: int, total: int)

class Victory extends RefCounted:
	var base_score: int
	var final_score: int
	var perfect_run: bool
	var capped: bool
	var celebration_started := false

	func _init(total: int, maximum: int, eligible: bool) -> void:
		base_score = total
		perfect_run = eligible
		capped = eligible and total > maximum - total
		final_score = total + mini(total, maximum - total) if eligible else total

@export_range(0, 99999, 1, "or_greater") var max_score: int = 99999:
	set(value):
		if _finished:
			return
		max_score = maxi(value, 0)
		_score = mini(_score, max_score)
		score_changed.emit(_score, max_score)
@export var sources: Array[ScoreSource] = []

var _score: int = 0
var _enabled_overrides: Dictionary = {}
var _finished := false
var _victory: Victory


func _enter_tree() -> void:
	add_to_group("score_system")


## Retorna o ganho efetivo (inclusive quando o teto limita o ganho).
## Fontes ausentes/desativadas e valores negativos não concedem pontos.
func award(source_id: StringName, amount_override: int = -1) -> int:
	if _finished:
		return 0
	for source in sources:
		if source == null or source.id != source_id:
			continue
		if not bool(_enabled_overrides.get(source_id, source.enabled)):
			return 0
		var amount := source.points if amount_override == -1 else amount_override
		if source_id == &"enemy_defeated" or source_id == &"obstacle_cleared":
			var player := get_tree().get_first_node_in_group("player")
			var effects := player.get_node_or_null("PowerUps") as PlayerPowerUps if player != null else null
			if effects != null and effects.double_points_remaining > 0.0:
				amount *= 2
		var gained := mini(maxi(amount, 0), max_score - _score)
		if gained > 0:
			_score += gained
			score_changed.emit(_score, max_score)
			points_awarded.emit(source_id, gained, _score)
		return gained
	return 0


func set_source_enabled(source_id: StringName, enabled: bool) -> void:
	# Não modifica Resources compartilhados com outra instância da fase.
	_enabled_overrides[source_id] = enabled


func get_score() -> int:
	return _score


func export_score() -> Dictionary:
	# Snapshot independente, pronto para JSON.stringify ou uma tela de resultados.
	return {"score": _score, "max_score": max_score}


func finish() -> int:
	_finished = true
	return _score


## Consolida apenas no caminho de vitória. Chamadas repetidas devolvem o mesmo resultado.
func finish_victory(took_damage: bool) -> Victory:
	if _finished:
		return _victory
	_victory = Victory.new(_score, max_score, not took_damage)
	_finished = true
	if _victory.final_score != _score:
		_score = _victory.final_score
		score_changed.emit(_score, max_score)
	return _victory


func reset() -> void:
	_finished = false
	_victory = null
	_score = 0
	score_changed.emit(_score, max_score)
