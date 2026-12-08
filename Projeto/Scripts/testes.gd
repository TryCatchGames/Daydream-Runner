extends Node2D

@onready var jogador: CharacterBody2D = $Player
@onready var trafego: Node2D = $Trafego


func get_scroll_speed() -> float:
	return 400.0


func _physics_process(_delta: float) -> void:
	# Mantém o Ninjinha disponível para a próxima tentativa.
	jogador.position.x = clampf(jogador.position.x, 50.0, 1230.0)
	for veiculo in trafego.get_children():
		if veiculo.position.x < -500.0:
			veiculo.queue_free()


func _on_car_spawned(veiculo: Node2D, _sequencia: int, _indice: int) -> void:
	veiculo.set("DAMAGE", 0)
