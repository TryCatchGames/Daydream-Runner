extends Node2D
## Gerencia sequências de carros sem depender de uma fase ou do script dos veículos.

signal sequence_started(sequence_index: int)
signal sequence_finished(sequence_index: int, spawned_car_count: int)
signal car_spawned(car: Node2D, sequence_index: int, position_in_sequence: int)

const MAX_CARS_PER_SEQUENCE := 32
const FALLBACK_HALF_WIDTH := 180.0

@export_category("Intervalo entre sequências")
@export_range(0.0, 60.0, 0.1, "suffix:s") var minimum_sequence_interval := 2.6
@export_range(0.0, 60.0, 0.1, "suffix:s") var maximum_sequence_interval := 4.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var initial_spawn_delay := 0.0

@export_category("Composição das sequências")
@export_range(0.0, 100.0, 0.1, "suffix:%") var initial_additional_car_chance_percent := 25.0
@export_range(0.0, 100.0, 0.1, "suffix:%") var chance_reduction_percent := 50.0
@export_range(0.0, 200.0, 0.5, "suffix:px") var distance_between_cars := 10.0

@export_category("Seleção dos veículos")
@export var available_car_scenes: Array[PackedScene] = []
@export var shiny_car_scene: PackedScene
@export_range(0.0, 100.0, 0.1, "suffix:%") var shiny_car_chance_percent := 5.0

@export_category("Ponto de spawn")
@export_node_path("Node2D") var spawn_container_path: NodePath
@export var spawn_position := Vector2(1480.0, 497.0)
@export var auto_start := true

@export_category("Velocidade dos veículos")
@export var car_speed := 700.0

var rng := RandomNumberGenerator.new()
var _spawn_enabled := false
var _sequence_index := 0
var _sequence_timer: Timer
var _warned_missing_scenes := false
var _warned_only_shiny := false


func _ready() -> void:
	rng.randomize()
	_sequence_timer = get_node_or_null("SequenceTimer") as Timer
	if _sequence_timer == null:
		_sequence_timer = Timer.new()
		_sequence_timer.name = "SequenceTimer"
		add_child(_sequence_timer)
	_sequence_timer.one_shot = true
	_sequence_timer.timeout.connect(_on_sequence_timer_timeout)
	if auto_start:
		start_spawning()


## Inicia uma sequência imediata ou respeita o atraso inicial configurado.
func start_spawning() -> void:
	if _spawn_enabled:
		return
	_spawn_enabled = true
	var atraso := maxf(initial_spawn_delay, 0.0)
	if atraso <= 0.0:
		_spawn_and_schedule_next()
	else:
		_sequence_timer.start(atraso)


## Para o temporizador e impede que novas sequências comecem.
func stop_spawning() -> void:
	_spawn_enabled = false
	if is_instance_valid(_sequence_timer):
		_sequence_timer.stop()


func is_spawning() -> bool:
	return _spawn_enabled


func _on_sequence_timer_timeout() -> void:
	_spawn_and_schedule_next()


func _spawn_and_schedule_next() -> void:
	if not _spawn_enabled:
		return
	var current_index := _sequence_index
	sequence_started.emit(current_index)
	var quantidade := _spawn_sequence()
	sequence_finished.emit(current_index, quantidade)
	_sequence_index += 1
	if _spawn_enabled:
		_sequence_timer.start(_random_sequence_interval())


func _random_sequence_interval() -> float:
	var minimo := minf(minimum_sequence_interval, maximum_sequence_interval)
	var maximo := maxf(minimum_sequence_interval, maximum_sequence_interval)
	return rng.randf_range(minimo, maximo)


## Retorna o total de carros após resolver todas as tentativas da sequência.
func _roll_sequence_car_count() -> int:
	var quantidade := 1
	var chance := clampf(initial_additional_car_chance_percent, 0.0, 100.0)
	var fator := clampf(chance_reduction_percent, 0.0, 100.0) / 100.0
	# Evita um laço infinito se Inspector deixar chance e fator em 100%.
	while quantidade < MAX_CARS_PER_SEQUENCE and chance > 0.0:
		if chance < 100.0 and rng.randf() * 100.0 >= chance:
			break
		quantidade += 1
		chance *= fator
	return quantidade


func _next_additional_chance_percent(chance_atual: float) -> float:
	return maxf(chance_atual, 0.0) * clampf(chance_reduction_percent, 0.0, 100.0) / 100.0


func _spawn_sequence() -> int:
	var container := _resolve_spawn_container()
	if container == null:
		push_error("CarSpawnManager: configure um Node2D válido para receber os carros.")
		return 0
	if _get_regular_car_scenes().is_empty() and not _shiny_is_available():
		if not _warned_missing_scenes:
			push_warning("CarSpawnManager: nenhuma cena de carro foi configurada.")
			_warned_missing_scenes = true
		return 0

	var quantidade := _roll_sequence_car_count()
	var anterior_x := spawn_position.x
	var borda_direita_anterior := 0.0
	var total_criado := 0
	for indice in quantidade:
		var cena := _choose_car_scene()
		if cena == null:
			break
		var instancia := cena.instantiate()
		var carro := instancia as Node2D
		if carro == null:
			instancia.free()
			push_error("CarSpawnManager: a cena configurada precisa ter uma raiz Node2D.")
			break

		var limites := _get_horizontal_collision_bounds(carro)
		var x := spawn_position.x
		if total_criado > 0:
			x = anterior_x + borda_direita_anterior - limites.x + maxf(distance_between_cars, 0.0)
		carro.position = Vector2(x, spawn_position.y)
		if "CAR_SPEED" in carro:
			carro.set("CAR_SPEED",car_speed)
		container.add_child(carro)
		car_spawned.emit(carro, _sequence_index, indice)
		total_criado += 1
		anterior_x = x
		borda_direita_anterior = limites.y
	return total_criado


func _resolve_spawn_container() -> Node2D:
	if not spawn_container_path.is_empty():
		var configurado := get_node_or_null(spawn_container_path) as Node2D
		if configurado != null:
			return configurado
		push_warning("CarSpawnManager: o caminho do contêiner é inválido; usando o pai Node2D.")
	var pai := get_parent() as Node2D
	return pai if pai != null else self


func _choose_car_scene() -> PackedScene:
	var cenas_regulares := _get_regular_car_scenes()

	var chance_shiny := clampf(shiny_car_chance_percent, 0.0, 100.0)
	var shiny_disponivel := _shiny_is_available()
	var shiny_selecionado := shiny_disponivel and (
		chance_shiny >= 100.0 or (chance_shiny > 0.0 and rng.randf() * 100.0 < chance_shiny)
	)
	if shiny_selecionado:
		return shiny_car_scene
	if not cenas_regulares.is_empty():
		return cenas_regulares[rng.randi_range(0, cenas_regulares.size() - 1)]
	if shiny_disponivel:
		if not _warned_only_shiny:
			push_warning("CarSpawnManager: só há um carro Shiny configurado; ele será usado como fallback.")
			_warned_only_shiny = true
		return shiny_car_scene
	return null


func _get_regular_car_scenes() -> Array[PackedScene]:
	var cenas_regulares: Array[PackedScene] = []
	for cena in available_car_scenes:
		if cena == null or cena == shiny_car_scene or cenas_regulares.has(cena):
			continue
		cenas_regulares.append(cena)
	return cenas_regulares


func _shiny_is_available() -> bool:
	return shiny_car_scene != null and available_car_scenes.has(shiny_car_scene)


## Calcula as bordas reais da colisão no espaço local do carro.
func _get_horizontal_collision_bounds(carro: Node2D) -> Vector2:
	var colisao := carro.get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	if colisao != null and not colisao.polygon.is_empty():
		var transformacao := _transform_to_car(carro, colisao)
		var pontos: Array[Vector2] = []
		for ponto in colisao.polygon:
			pontos.append(transformacao * ponto)
		return _horizontal_bounds_from_points(pontos)

	var sprite := carro.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null:
		var retangulo: Rect2 = sprite.get_rect()
		var transformacao := _transform_to_car(carro, sprite)
		return _horizontal_bounds_from_points([
			transformacao * retangulo.position,
			transformacao * Vector2(retangulo.end.x, retangulo.position.y),
			transformacao * retangulo.end,
			transformacao * Vector2(retangulo.position.x, retangulo.end.y),
		])

	return Vector2(-FALLBACK_HALF_WIDTH, FALLBACK_HALF_WIDTH)


func _transform_to_car(carro: Node2D, descendente: Node2D) -> Transform2D:
	var transformacao := Transform2D.IDENTITY
	var atual: Node = descendente
	while atual != carro:
		var atual_2d := atual as Node2D
		if atual_2d == null or atual.get_parent() == null:
			return Transform2D.IDENTITY
		transformacao = atual_2d.transform * transformacao
		atual = atual.get_parent()
	return transformacao


func _horizontal_bounds_from_points(pontos: Array[Vector2]) -> Vector2:
	if pontos.is_empty():
		return Vector2(-FALLBACK_HALF_WIDTH, FALLBACK_HALF_WIDTH)
	var minimo := pontos[0].x
	var maximo := pontos[0].x
	for ponto in pontos:
		minimo = minf(minimo, ponto.x)
		maximo = maxf(maximo, ponto.x)
	return Vector2(minimo, maximo)
