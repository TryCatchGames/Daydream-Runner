class_name DodgeComboRules
extends Resource
## Configuração compartilhada pelas fases. Cada placar usa uma cópia por tentativa.

const LAST_TIER := 3

@export var enabled := true
@export_group("Nível 1")
@export_range(1, 100, 1, "or_greater") var first_threshold := 5
@export_range(1.01, 10.0, 0.01, "or_greater", "suffix:×") var first_multiplier := 1.5
@export_group("Nível 2")
@export_range(2, 100, 1, "or_greater") var second_threshold := 10
@export_range(1.01, 10.0, 0.01, "or_greater", "suffix:×") var second_multiplier := 2.0
@export_group("Nível 3")
@export_range(3, 100, 1, "or_greater") var third_threshold := 20
@export_range(1.01, 10.0, 0.01, "or_greater", "suffix:×") var third_multiplier := 3.0


func is_valid() -> bool:
	return (
		0 < first_threshold and first_threshold < second_threshold and second_threshold < third_threshold
		and 1.0 < first_multiplier and first_multiplier < second_multiplier
		and second_multiplier < third_multiplier and is_finite(third_multiplier)
	)


func tier_at(count: int) -> int:
	if count >= third_threshold:
		return LAST_TIER
	if count >= second_threshold:
		return 2
	if count >= first_threshold:
		return 1
	return 0


func multiplier_at(tier: int) -> float:
	match tier:
		1: return first_multiplier
		2: return second_multiplier
		3: return third_multiplier
		_: return 1.0


func progress_at(count: int) -> float:
	match tier_at(count):
		0: return float(count) / first_threshold
		1: return float(count - first_threshold) / (second_threshold - first_threshold)
		2: return float(count - second_threshold) / (third_threshold - second_threshold)
		_: return 1.0
