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

@export_category("Ônibus")
@export var bus_enabled := false
@export var bus_scene: PackedScene
@export_range(0.0, 100.0, 0.1, "suffix:%") var bus_spawn_chance_percent := 10.0
@export_range(1, 20, 1, "or_greater") var minimum_cars_between_buses := 3
@export_range(0.0, 2000.0, 10.0, "or_greater", "suffix:px") var bus_safety_spacing := 780.0
## -1 mantém o valor configurado na cena do ônibus.
@export_range(-1, 99999, 1, "or_greater") var bus_score_override := -1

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
var _cars_since_bus := -1
var _active_bus: Node2D
var time_until_traffic_stop: Callable
var require_cars_to_clear_before_stop := false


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

	if _try_spawn_bus(container):
		return 1

	var quantidade := _roll_sequence_car_count()
	var anterior_x := spawn_position.x
	var borda_direita_anterior := 0.0
	var total_criado := 0
	var limite_direito := INF
	if require_cars_to_clear_before_stop and time_until_traffic_stop.is_valid():
		limite_direito = _view_edges().x + car_speed * float(time_until_traffic_stop.call())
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
		elif is_instance_valid(_active_bus):
			x = _get_first_car_position_after_bus(container, limites.x)
		carro.position = Vector2(x, spawn_position.y)
		if container.to_global(carro.position).x + limites.y > limite_direito:
			carro.free()
			break
		if "CAR_SPEED" in carro:
			carro.set("CAR_SPEED",car_speed)
		container.add_child(carro)
		if _cars_since_bus >= 0:
			_cars_since_bus += 1
		car_spawned.emit(carro, _sequence_index, indice)
		total_criado += 1
		anterior_x = x
		borda_direita_anterior = limites.y
	return total_criado


func _get_first_car_position_after_bus(container: Node2D, front: float) -> float:
	var bus_back := _active_bus.position.x + _get_horizontal_collision_bounds(_active_bus).y
	var first_position := maxf(spawn_position.x, bus_back + bus_safety_spacing - front)
	for child in container.get_children():
		var car := child as Node2D
		if car == null or car == _active_bus or car.is_queued_for_deletion() or not car.is_in_group("car_platform"):
			continue
		var back := car.position.x + _get_horizontal_collision_bounds(car).y
		first_position = maxf(first_position, back + distance_between_cars - front)
	return first_position


func _try_spawn_bus(container: Node2D) -> bool:
	if not bus_enabled or bus_scene == null or car_speed <= 0.0:
		return false
	if _cars_since_bus >= 0 and _cars_since_bus < maxi(1, minimum_cars_between_buses):
		return false
	if is_instance_valid(_active_bus) or bus_spawn_chance_percent <= 0.0:
		return false
	if bus_spawn_chance_percent < 100.0 and rng.randf() * 100.0 >= bus_spawn_chance_percent:
		return false

	var candidate := bus_scene.instantiate()
	var bus := candidate as Node2D
	if bus == null or not "CAR_SPEED" in bus:
		candidate.free()
		return false
	var edges := _get_horizontal_collision_bounds(bus)
	# Reserva também tempo de reação para quem já está perto da borda direita.
	var world_right := _view_edges().y
	var local_right := container.to_local(Vector2(world_right, container.global_position.y)).x
	bus.position = Vector2(maxf(spawn_position.x, local_right + 520.0 - edges.x), spawn_position.y)
	var world_edges := _translate_edges(edges, container.to_global(bus.position).x)
	var left := _view_edges().x
	if (
		time_until_traffic_stop.is_valid()
		and (world_edges.y - left) / car_speed > float(time_until_traffic_stop.call())
	):
		bus.free()
		return false

	var conveyor := get_tree().get_first_node_in_group("esteira")
	var road_speed := float(conveyor.call("get_scroll_speed")) if conveyor != null else 0.0
	if not _has_room_for_bus(container, world_edges, road_speed):
		bus.free()
		return false

	bus.set("CAR_SPEED", car_speed)
	if bus_score_override >= 0 and "score_points" in bus:
		bus.set("score_points", bus_score_override)
	container.add_child(bus)
	_active_bus = bus
	_cars_since_bus = 0
	car_spawned.emit(bus, _sequence_index, 0)
	return true


func _has_room_for_bus(container: Node2D, bus_edges: Vector2, road_speed: float) -> bool:
	for child in container.get_children():
		var obstacle := child as Node2D
		if obstacle == null or obstacle.is_queued_for_deletion():
			continue
		var other_edges: Vector2
		var other_speed: float
		if obstacle is Area2D:
			var passage := obstacle.get_node_or_null("ObstaclePass") as ObstaclePass
			if passage == null:
				continue
			var bounds := passage.get_world_bounds()
			other_edges = Vector2(bounds.position.x, bounds.end.x)
			other_speed = road_speed
		elif "CAR_SPEED" in obstacle:
			other_edges = _translate_edges(_get_horizontal_collision_bounds(obstacle), obstacle.global_position.x)
			other_speed = float(obstacle.get("CAR_SPEED"))
		else:
			continue
		if not _has_bus_gap(bus_edges, other_edges, other_speed):
			return false
	return true


## Pode adiar um buraco sem consumir seu slot quando o ônibus sairia perto dele.
func can_spawn_road_hazard(obstacle: Area2D, road_speed: float) -> bool:
	if not is_instance_valid(_active_bus):
		return true
	var collision := obstacle.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision == null or collision.shape == null:
		return true
	var container := _resolve_spawn_container()
	var bounds := container.global_transform * obstacle.transform * collision.transform * collision.shape.get_rect()
	var bus_edges := _translate_edges(_get_horizontal_collision_bounds(_active_bus), _active_bus.global_position.x)
	return _has_bus_gap(bus_edges, Vector2(bounds.position.x, bounds.end.x), road_speed)


## Chamado pelas fases após o limite normal de limpeza do tráfego.
func can_remove_offscreen(vehicle: Node2D) -> bool:
	if vehicle != _active_bus:
		return true
	var tail := vehicle.global_position.x + _get_horizontal_collision_bounds(vehicle).y
	return tail < _view_edges().x - 70.0


func _has_bus_gap(bus_edges: Vector2, other_edges: Vector2, other_speed: float) -> bool:
	if other_speed <= 0.0:
		return false
	var view := _view_edges()
	if other_edges.y < view.x or bus_edges.y < view.x:
		return true
	var gap_time := bus_safety_spacing / car_speed
	var bus_goes_first := true
	var other_goes_first := true
	# As diferenças de tempo são lineares em X. Checar as duas extremidades
	# garante a mesma ordem e a folga em todo o corredor jogável.
	for x in [view.x, view.y]:
		bus_goes_first = bus_goes_first and (other_edges.x - x) / other_speed - (bus_edges.y - x) / car_speed >= gap_time
		other_goes_first = other_goes_first and (bus_edges.x - x) / car_speed - (other_edges.y - x) / other_speed >= gap_time
	return bus_goes_first or other_goes_first


func _view_edges() -> Vector2:
	var canvas_to_world := get_canvas_transform().affine_inverse()
	return Vector2((canvas_to_world * Vector2.ZERO).x, (canvas_to_world * Vector2(get_viewport_rect().size.x, 0.0)).x)


func _translate_edges(edges: Vector2, x: float) -> Vector2:
	return edges + Vector2(x, x)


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
