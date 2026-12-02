@tool
extends Node2D

@export_group("Ambiente")
@export var cor_ambiente := Color(1.0, 0.99, 0.96, 1.0):
	set(value):
		cor_ambiente = value
		_aplicar_configuracao()

@export_group("Sol")
@export var cor_sol := Color(1.0, 0.93, 0.81, 1.0):
	set(value):
		cor_sol = value
		_aplicar_configuracao()

@export_range(0.0, 1.0, 0.01) var energia_sol := 0.12:
	set(value):
		energia_sol = value
		_aplicar_configuracao()

@export_range(-180.0, 180.0, 0.1) var rotacao_sol_graus := -20.0:
	set(value):
		rotacao_sol_graus = value
		_aplicar_configuracao()

@export_range(0.0, 1.0, 0.01) var altura_sol := 0.8:
	set(value):
		altura_sol = value
		_aplicar_configuracao()


func _ready() -> void:
	_aplicar_configuracao()


func _aplicar_configuracao() -> void:
	var ambiente := get_node_or_null("Ambiente") as CanvasModulate
	if ambiente != null:
		ambiente.color = cor_ambiente

	var sol := get_node_or_null("Sol") as DirectionalLight2D
	if sol != null:
		sol.color = cor_sol
		sol.energy = energia_sol
		sol.rotation_degrees = rotacao_sol_graus
		sol.height = altura_sol
