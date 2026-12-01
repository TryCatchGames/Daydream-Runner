extends Node2D
## Controla o deslocamento; cada faixa visual determina o próprio período.

@export_range(0.0, 1000.0, 0.1, "or_greater") var CAR_SPEED = 400.0
@export var scrolling_enabled := true
## Faixa de prédios que deve ceder espaço a cada cruzamento.
@export var fachadas: SceneryLoopLayer

const Percurso := preload("res://Scripts/percurso_esquinas.gd")
const Composicao := preload("res://Scripts/scenery_corner_composition.gd")
var _layers: Array[SceneryLoopLayer] = []
@onready var _event_visuals := get_node_or_null("EventosVisuais") as Node2D
@onready var percurso := get_node_or_null("Percurso") as Percurso
var _event_origin := 0.0
var _composicao: Composicao

func _ready() -> void:
	add_to_group("esteira")
	if _event_visuals != null:
		_event_origin = _event_visuals.position.x
	for child in get_children():
		if child is SceneryLoopLayer:
			_layers.append(child)
	var estrada := get_node_or_null("Estrada") as SceneryLoopLayer
	if percurso != null and not percurso.paradas.is_empty() and estrada != null and estrada.runtime_renderer != null:
		_composicao = Composicao.new()
		add_child(_composicao)
		move_child(_composicao, estrada.get_index() + 1)
		_composicao.configurar(estrada, fachadas, percurso)
		_composicao.atualizar(0.0)
		get_viewport().size_changed.connect(_atualizar_composicao)


func set_scrolling_enabled(enabled: bool) -> void:
	scrolling_enabled = enabled


func get_scroll_speed() -> float:
	return CAR_SPEED if scrolling_enabled and is_physics_processing() else 0.0


func _physics_process(delta: float) -> void:
	var restante := get_scroll_speed() * delta
	while restante > 0 and scrolling_enabled:
		var passo := restante
		if percurso != null:
			passo = minf(passo, percurso.ate_parada())
			if percurso.parar_no_fim:
				passo = minf(passo, maxf(0, percurso.fim - percurso.distancia))
		_avancar(passo)
		restante -= passo
		if percurso != null and percurso.parar_no_fim and percurso.distancia >= percurso.fim:
			set_scrolling_enabled(false)

func _avancar(distance: float) -> void:
	for layer in _layers:
		layer.advance(distance)
	if _event_visuals != null:
		if percurso != null:
			_event_visuals.position.x = _event_origin - (percurso.distancia + distance)
		else:
			_event_visuals.position.x -= distance
	if percurso != null:
		percurso.avancar(distance)
		_atualizar_composicao()

func _atualizar_composicao() -> void:
	if _composicao != null:
		_composicao.atualizar(percurso.distancia)
