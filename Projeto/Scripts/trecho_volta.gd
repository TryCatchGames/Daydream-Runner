extends Resource
## Uma corrida e o encontro que a encerra. O último trecho termina em casa.

const OFFENSIVE_DASH := preload("res://Scenes/PowerUps/OffensiveDash.tscn")
const PowerUpScript := preload("res://Scripts/power_up.gd")

@export_group("Corrida")
## Duração da reta após o último cruzamento, usada no recurso Rua de Casa.
## Nos trechos com semáforo, a distância vem da geometria da estrada.
@export_range(1, 180, 0.5) var corrida := 45.0
## Cada entrada indica os segundos até o próximo obstáculo. O padrão repete.
@export var intervalos := PackedFloat32Array([3.0, 2.4, 4.0])
@export var obstaculos: Array[PackedScene] = []
@export_group("Semáforo")
@export_range(1, 180, 0.5) var batalha := 60.0
@export_range(1, 12) var limite := 3
@export_range(0.5, 30, 0.1) var reposicao := 5.0
@export var inimigos: Array[PackedScene] = []
@export_group("Coletas")
@export_range(2, 60, 0.5) var intervalo_coleta := 12.0
@export var coletas: Array[PackedScene] = []


static func sortear_cena(cenas: Array[PackedScene], rng: RandomNumberGenerator) -> PackedScene:
	var validas := cenas.filter(func(cena: PackedScene) -> bool: return cena != null)
	if validas.is_empty():
		return null
	return validas[rng.randi_range(0, validas.size() - 1)]


static func sortear_coleta(
	cenas: Array[PackedScene], rng: RandomNumberGenerator, oferecer_dash := false
) -> PackedScene:
	var validas := cenas.filter(func(cena: PackedScene) -> bool:
		return cena != null and cena != OFFENSIVE_DASH
	)
	if validas.is_empty():
		return null
	var multiplicador: float = PowerUpScript.offensive_dash_settings.spawn_weight_multiplier
	if not oferecer_dash or multiplicador <= 0.0:
		return validas[rng.randi_range(0, validas.size() - 1)]

	# Cada entrada antiga mantém peso 1, inclusive as duplicatas do Inspector.
	var pesos_por_tipo: Dictionary[PackedScene, int] = {}
	var pesos := PackedFloat32Array()
	var maior_peso := 0
	for cena: PackedScene in validas:
		var peso: int = pesos_por_tipo.get(cena, 0) + 1
		pesos_por_tipo[cena] = peso
		maior_peso = maxi(maior_peso, peso)
		pesos.append(1.0)
	validas.append(OFFENSIVE_DASH)
	pesos.append(maior_peso * multiplicador)
	return validas[rng.rand_weighted(pesos)]
