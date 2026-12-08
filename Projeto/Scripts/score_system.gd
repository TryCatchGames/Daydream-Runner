class_name ScoreSystem
extends Node
## Estado local da fase. O HUD pode ser substituído sem alterar as fontes.

signal score_changed(total: int, maximum: int)
signal points_awarded(source_id: StringName, amount: int, total: int)
signal combo_changed(count: int)

const OBSTACLE_SOURCE := &"obstacle_cleared"
const ENEMY_SOURCE := &"enemy_defeated"

class Victory extends RefCounted:
	var base_score: int
	var final_score: int
	var perfect_run: bool
	var capped: bool
	var celebration_started := false
	var best_combo: int
	var reached_max_combo_tier: bool

	func _init(total: int, maximum: int, eligible: bool, best := 0, reached_max := false) -> void:
		base_score = total
		perfect_run = eligible
		capped = eligible and total > maximum - total
		final_score = total + mini(total, maximum - total) if eligible else total
		best_combo = best
		reached_max_combo_tier = reached_max

@export_range(0, 99999, 1, "or_greater") var max_score: int = 99999:
	set(value):
		if _finished:
			return
		max_score = maxi(value, 0)
		_score = mini(_score, max_score)
		score_changed.emit(_score, max_score)
@export var sources: Array[ScoreSource] = []
@export var combo_configuration: DodgeComboRules

var _score: int = 0
var _enabled_overrides: Dictionary = {}
var _finished := false
var _victory: Victory
var _combo_rules: DodgeComboRules
var _current_combo := 0
var _best_combo := 0
var _combo_player: Node


func _enter_tree() -> void:
	add_to_group("score_system")
	if combo_configuration == null or not combo_configuration.enabled:
		_combo_rules = null
	elif combo_configuration.is_valid():
		_combo_rules = combo_configuration.duplicate() as DodgeComboRules
	else:
		push_warning("Configuração de combo inválida. Usando os níveis padrão de esquivas.")
		_combo_rules = DodgeComboRules.new()


## Retorna o ganho efetivo (inclusive quando o teto limita o ganho).
## Fontes ausentes/desativadas e valores negativos não concedem pontos.
func award(source_id: StringName, amount_override: int = -1) -> int:
	if _finished or _score >= max_score:
		return 0
	for source in sources:
		if source == null or source.id != source_id:
			continue
		if not bool(_enabled_overrides.get(source_id, source.enabled)):
			return 0
		var amount := source.points if amount_override == -1 else amount_override
		if amount <= 0:
			return 0
		var advances_combo := source_id == OBSTACLE_SOURCE and _combo_rules != null
		var double_points := 1
		if source_id == ENEMY_SOURCE or source_id == OBSTACLE_SOURCE:
			var player := get_tree().get_first_node_in_group("player")
			if advances_combo:
				_bind_combo_player(player)
				_current_combo += 1
				_best_combo = maxi(_best_combo, _current_combo)
			var effects := player.get_node_or_null("PowerUps") as PlayerPowerUps if player != null else null
			if effects != null and effects.double_points_remaining > 0.0:
				double_points = 2
		var available := max_score - _score
		var multiplier := get_combo_multiplier() if advances_combo else 1.0
		var gained: int
		if multiplier > 1.0:
			var adjusted := float(amount) * multiplier * double_points
			gained = available if adjusted >= float(available) else roundi(adjusted)
		else:
			gained = mini(amount * double_points, available)
		if gained > 0:
			_score += gained
			score_changed.emit(_score, max_score)
			points_awarded.emit(source_id, gained, _score)
		if advances_combo:
			combo_changed.emit(_current_combo)
		return gained
	return 0


func _bind_combo_player(player: Node) -> void:
	if player == _combo_player:
		return
	if is_instance_valid(_combo_player):
		_combo_player.disconnect(&"damage_received", _clear_combo)
	_combo_player = player if player != null and player.has_signal(&"damage_received") else null
	if _combo_player != null:
		_combo_player.connect(&"damage_received", _clear_combo)


func get_current_combo() -> int:
	return _current_combo


func get_best_combo() -> int:
	return _best_combo


func has_dodge_combo() -> bool:
	return _combo_rules != null


func get_combo_tier() -> int:
	return _combo_rules.tier_at(_current_combo) if _combo_rules != null else 0


func get_combo_multiplier() -> float:
	return get_tier_multiplier(get_combo_tier())


func get_tier_multiplier(tier: int) -> float:
	return _combo_rules.multiplier_at(tier) if _combo_rules != null else 1.0


func get_combo_progress() -> float:
	return _combo_rules.progress_at(_current_combo) if _combo_rules != null else 0.0


func _clear_combo() -> void:
	if _current_combo == 0:
		return
	_current_combo = 0
	combo_changed.emit(0)


func set_source_enabled(source_id: StringName, enabled: bool) -> void:
	# Não modifica Resources compartilhados com outra instância da fase.
	_enabled_overrides[source_id] = enabled


func get_score() -> int:
	return _score


func format_score() -> String:
	return str(_score).pad_zeros(maxi(5, str(max_score).length()))


func export_score() -> Dictionary:
	# Snapshot independente, pronto para JSON.stringify ou uma tela de resultados.
	return {"score": _score, "max_score": max_score}


func finish() -> int:
	_finished = true
	_clear_combo()
	return _score


## Consolida apenas no caminho de vitória. Chamadas repetidas devolvem o mesmo resultado.
func finish_victory(took_damage: bool) -> Victory:
	if _finished:
		return _victory
	var reached_max := _combo_rules != null and _combo_rules.tier_at(_best_combo) == DodgeComboRules.LAST_TIER
	_victory = Victory.new(_score, max_score, not took_damage, _best_combo, reached_max)
	_finished = true
	if _victory.final_score != _score:
		_score = _victory.final_score
		score_changed.emit(_score, max_score)
	return _victory


func reset() -> void:
	_finished = false
	_victory = null
	_score = 0
	_best_combo = 0
	_clear_combo()
	score_changed.emit(_score, max_score)
