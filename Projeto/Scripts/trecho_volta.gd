extends Resource
## Uma corrida e o encontro que a encerra. O último trecho termina em casa.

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
