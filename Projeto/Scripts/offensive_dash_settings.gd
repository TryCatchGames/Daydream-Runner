extends Resource

@export_range(1, 20, 1, "or_greater") var damage := 1
@export_range(0.1, 120.0, 0.1, "or_greater", "suffix:s") var duration := 10.0
## Multiplicador sobre o maior peso normal entre os tipos da oferta.
@export_range(0.0, 5.0, 0.05, "or_greater") var spawn_weight_multiplier := 1.25
