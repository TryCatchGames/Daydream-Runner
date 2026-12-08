extends CharacterBody2D

const BOLA_DE_FOGO := preload("res://Scenes/Outros/bola_de_fogo.tscn")

signal projectile_fired(projectile: Area2D)

@export var velocidade_voo := 120.0
@export var distancia_segura := 250.0
@export var intervalo_ataque := 3.0
@export var vida_maxima := 2

const DISTANCIA_EXTRA_APOS_DISPARO := 100.0
const TOLERANCIA_DISTANCIA := 12.0
const LIMIAR_VIRADA := 12.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var ponto_disparo: Marker2D = $AnimatedSprite2D/PontoDisparo
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var audio_fire: AudioStreamPlayer = $Fire
@onready var audio_die: AudioStreamPlayer = $Morte

var jogador: Node2D
var tempo_ataque := 7.0
var ataque_disparado := false
var primeiro_disparo_feito := false
var reposicionando := false
var tempo_reposicionamento := 0.0
var destino_reposicionamento := Vector2.ZERO
var health: float = vida_maxima
var morreu := false
var pontos_concedidos := false


func _ready() -> void:
	add_to_group("inimigo")
	tempo_ataque = intervalo_ataque
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.play("voando")


func _physics_process(delta: float) -> void:
	if morreu:
		return
	if animated_sprite.animation == "dano":
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if not is_instance_valid(jogador):
		jogador = get_tree().get_first_node_in_group("player") as Node2D

	if not is_instance_valid(jogador):
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var distancia := global_position.distance_to(jogador.global_position)
	var distancia_objetivo := distancia_segura
	if primeiro_disparo_feito:
		distancia_objetivo += DISTANCIA_EXTRA_APOS_DISPARO

	if animated_sprite.animation == "ataque":
		velocity = Vector2.ZERO
	elif reposicionando:
		tempo_reposicionamento -= delta
		var distancia_ate_destino := global_position.distance_to(destino_reposicionamento)
		if tempo_reposicionamento <= 0.0 or distancia_ate_destino <= 12.0:
			reposicionando = false
			velocity = Vector2.ZERO
		elif distancia < distancia_segura - TOLERANCIA_DISTANCIA:
			reposicionando = false
			velocity = jogador.global_position.direction_to(global_position) * velocidade_voo
			_set_facing(velocity.x)
		else:
			velocity = global_position.direction_to(destino_reposicionamento) * velocidade_voo
			if not is_zero_approx(velocity.x):
				_set_facing(velocity.x)
	else:
		if not primeiro_disparo_feito and distancia > distancia_segura:
			velocity = global_position.direction_to(jogador.global_position) * velocidade_voo
			if not is_zero_approx(velocity.x):
				_set_facing(velocity.x)
		elif primeiro_disparo_feito and distancia > distancia_objetivo + TOLERANCIA_DISTANCIA:
			velocity = global_position.direction_to(jogador.global_position) * velocidade_voo
			if not is_zero_approx(velocity.x):
				_set_facing(velocity.x)
		elif primeiro_disparo_feito and distancia < distancia_objetivo - TOLERANCIA_DISTANCIA:
			velocity = jogador.global_position.direction_to(global_position) * velocidade_voo
			_set_facing(velocity.x)
		else:
			velocity = Vector2.ZERO
			var diferenca_x := jogador.global_position.x - global_position.x
			if not is_zero_approx(diferenca_x):
				_set_facing(diferenca_x)

	if primeiro_disparo_feito:
		tempo_ataque -= delta
	if animated_sprite.animation != "ataque" and not reposicionando:
		if (not primeiro_disparo_feito and distancia <= distancia_segura) or (primeiro_disparo_feito and tempo_ataque <= 0.0):
			_iniciar_ataque()

	move_and_slide()


func _iniciar_ataque() -> void:
	ataque_disparado = false
	animated_sprite.play("ataque")


func _set_facing(direcao_x: float) -> void:
	if absf(direcao_x) < LIMIAR_VIRADA:
		return
	var olhando_para_esquerda := direcao_x > 0.0
	animated_sprite.flip_h = olhando_para_esquerda
	ponto_disparo.position.x = -absf(ponto_disparo.position.x) if olhando_para_esquerda else absf(ponto_disparo.position.x)


func _on_frame_changed() -> void:
	if animated_sprite.animation == "ataque" and animated_sprite.frame >= 4 and not ataque_disparado:
		ataque_disparado = true
		_disparar_bola_de_fogo()


func _disparar_bola_de_fogo() -> void:
	if morreu or not is_instance_valid(jogador):
		return
	var bola := BOLA_DE_FOGO.instantiate()
	bola.direction = ponto_disparo.global_position.direction_to(jogador.global_position)
	get_tree().current_scene.add_child(bola)
	bola.global_position = ponto_disparo.global_position
	audio_fire.play()
	projectile_fired.emit(bola)
	primeiro_disparo_feito = true
	tempo_ataque = intervalo_ataque
	_iniciar_reposicionamento()


func _iniciar_reposicionamento() -> void:
	var direcao_para_fora := jogador.global_position.direction_to(global_position)
	if direcao_para_fora.length_squared() < 0.001:
		direcao_para_fora = Vector2.RIGHT
	var desvio := randf_range(-PI / 3.0, PI / 3.0)
	var direcao_destino := direcao_para_fora.rotated(desvio)
	var distancia := randf_range(
		distancia_segura + DISTANCIA_EXTRA_APOS_DISPARO,
		distancia_segura + DISTANCIA_EXTRA_APOS_DISPARO + 80.0
	)
	destino_reposicionamento = jogador.global_position + direcao_destino * distancia
	tempo_reposicionamento = randf_range(1.2, 2.0)
	reposicionando = true


func _on_animation_finished() -> void:
	if animated_sprite.animation == "ataque":
		animated_sprite.play("voando")
	elif animated_sprite.animation == "dano":
		animated_sprite.play("voando")
	elif animated_sprite.animation == "morte":
		queue_free()


func take_damage(amount: float = 1.0, _attacker: Node2D = null) -> void:
	if morreu or amount <= 0:
		return

	health = maxf(health - amount, 0.0)
	if is_zero_approx(health):
		_die()
	else:
		animated_sprite.play("dano")


func _die() -> void:
	morreu = true
	velocity = Vector2.ZERO
	reposicionando = false
	tempo_reposicionamento = 0.0
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	body_shape.set_deferred("disabled", true)
	animated_sprite.play("morte")
	audio_die.play()
	_award_score()


func is_dying() -> bool:
	return morreu


func _award_score() -> void:
	if pontos_concedidos:
		return
	pontos_concedidos = true
	var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score != null:
		score.award(&"enemy_defeated")
