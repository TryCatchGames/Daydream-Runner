class_name InimigoBossFinal
extends CharacterBody2D

enum State { START, IDLE, WALK, ATTACK, ATTACK2, HURT, PHASE_TRANSITION, RUN_ATTACK, DEATH, DEAD }
enum CombatPhase { FASE_1, FASE_2 }

const DEATH_EXPLOSION_FRAME := 35

@export_group("Vida e dano")
@export_range(1, 100, 1) var vida_fase1 := 30
@export_range(1, 100, 1) var vida_fase2 := 40
@export_range(0, 100, 1) var dano_attack := 2
@export_range(0, 100, 1) var dano_attack2 := 1
@export_range(0, 100, 1) var dano_runattack := 1
@export_range(0, 10, 1) var dano_contato := 1
@export_range(0.0, 5.0, 0.05, "suffix:s") var intervalo_protecao_apos_dois_golpes := 1.0

@export_group("Pesos e intervalo dos ataques")
@export_range(0.0, 100.0, 0.1) var peso_attack_fase1 := 1.0
@export_range(0.0, 100.0, 0.1) var peso_attack2_fase1 := 3.0
@export_range(0.0, 100.0, 0.1) var peso_attack_fase2 := 1.0
@export_range(0.0, 100.0, 0.1) var peso_attack2_fase2 := 3.0
@export_range(0.0, 10.0, 0.05, "suffix:s") var intervalo_ataque_min := 0.35
@export_range(0.0, 10.0, 0.05, "suffix:s") var intervalo_ataque_max := 0.65
@export_range(0.0, 10.0, 0.05, "suffix:s") var atraso_ataque_inicial := 0.0
@export_range(0.1, 60.0, 0.1, "suffix:s") var intervalo_runattack := 15.0

@export_group("Movimento")
@export_range(0.0, 600.0, 1.0, "suffix:px/s") var velocidade_caminhada := 90.0
@export_range(0.0, 600.0, 1.0, "suffix:px/s") var velocidade_runattack := 260.0
@export_range(0.0, 1000.0, 1.0, "suffix:px") var distancia_maxima_runattack := 340.0
@export_range(0.0, 300.0, 1.0, "suffix:px") var distancia_parada := 100.0
@export_range(0.0, 600.0, 1.0, "suffix:px") var alcance_ataque := 185.0
@export_range(0.0, 300.0, 1.0, "suffix:px") var tolerancia_vertical_ataque := 95.0

@export_group("Quadros de ativacao das hitboxes")
@export_range(0, 15, 1) var attack_fase1_quadro_inicial := 9
@export_range(0, 15, 1) var attack_fase1_quadro_final := 13
@export_range(0, 13, 1) var attack2_fase1_quadro_inicial := 7
@export_range(0, 13, 1) var attack2_fase1_quadro_final := 11
@export_range(0, 15, 1) var attack_fase2_quadro_inicial := 7
@export_range(0, 15, 1) var attack_fase2_quadro_final := 11
@export_range(0, 13, 1) var attack2_fase2_quadro_inicial := 7
@export_range(0, 13, 1) var attack2_fase2_quadro_final := 11
@export_range(0, 24, 1) var runattack_quadro_inicial := 9
@export_range(0, 24, 1) var runattack_quadro_final := 24

@export_group("Hitboxes do corpo")
@export var posicao_hitbox_corpo := Vector2(-2.0, 14.0)
@export var tamanho_corpo_idle_fase1 := Vector2(74.0, 78.0)
@export var tamanho_corpo_ataque_fase1 := Vector2(74.0, 78.0)
@export var tamanho_corpo_hurt_fase1 := Vector2(70.0, 76.0)
@export var tamanho_corpo_idle_fase2 := Vector2(78.0, 82.0)
@export var tamanho_corpo_ataque_fase2 := Vector2(78.0, 82.0)
@export var tamanho_corpo_hurt_fase2 := Vector2(74.0, 80.0)

@export_group("Hitboxes ofensivas")
@export var tamanho_hitbox_attack_fase1 := Vector2(82.0, 58.0)
@export var tamanho_hitbox_attack2_fase1 := Vector2(76.0, 64.0)
@export var tamanho_hitbox_attack_fase2 := Vector2(86.0, 62.0)
@export var tamanho_hitbox_attack2_fase2 := Vector2(80.0, 68.0)
@export var tamanho_hitbox_runattack := Vector2(92.0, 68.0)
@export var deslocamento_hitbox_ofensiva := Vector2(54.0, 24.0)

@export_group("Efeito da transicao")
@export_range(0.0, 1.0, 0.01) var opacidade_explosao := 0.25
@export var deslocamento_explosao := Vector2(0.0, 18.0)

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_area: BossFinalHitbox = $AttackArea
@onready var attack_shape: CollisionShape2D = $AttackArea/AttackShape
@onready var run_attack_shape: CollisionShape2D = $AttackArea/RunAttackShape
@onready var contact_area: Area2D = $ContactArea
@onready var contact_shape: CollisionShape2D = $ContactArea/ContactShape
@onready var explosion_sprite: AnimatedSprite2D = $ExplosionSprite

var health := 30
var max_health := 30
var phase: CombatPhase = CombatPhase.FASE_1
var state: State = State.START
var facing_left := true
var attack_cooldown := 0.0
var runattack_timer := 15.0
var damage_protection_timer := 0.0
var accepted_hits_before_protection := 0
var run_travelled := 0.0
var run_direction := 1.0
var transition_explosion_played := false
var battle_stopped := false
var _body_rectangle: RectangleShape2D

signal health_changed(current_health: int, maximum_health: int)
signal phase_changed(phase_number: int)
signal died


func _ready() -> void:
	add_to_group("inimigo")
	add_to_group("chefe_final")
	collision_layer = 8
	collision_mask = 1
	health = vida_fase1
	max_health = vida_fase1
	attack_cooldown = atraso_ataque_inicial

	var source_shape := body_collision.shape as RectangleShape2D
	if source_shape != null:
		_body_rectangle = source_shape.duplicate() as RectangleShape2D
		body_collision.shape = _body_rectangle
		contact_shape.shape = _body_rectangle.duplicate()

	# Estas animações são ações completas. Os estados de repouso e caminhada repetem.
	for animation_name in [
		&"start", &"attack", &"attack2", &"hurt", &"morte", &"explosão",
		&"attack_fase2", &"attack2_fase2", &"hurt_fase2", &"morte_fase2", &"runattack_fase2"
	]:
		animated_sprite.sprite_frames.set_animation_loop(animation_name, false)
	animated_sprite.sprite_frames.set_animation_loop(&"idle", true)
	animated_sprite.sprite_frames.set_animation_loop(&"walk", true)
	animated_sprite.sprite_frames.set_animation_loop(&"idle_fase2", true)
	animated_sprite.sprite_frames.set_animation_loop(&"walk_fase2", true)

	animated_sprite.frame_changed.connect(_on_frame_changed)
	animated_sprite.animation_changed.connect(_on_animation_changed)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	attack_area.player_hit.connect(_on_attack_area_player_hit)
	contact_area.body_entered.connect(_on_contact_area_body_entered)
	explosion_sprite.animation_finished.connect(_on_explosion_finished)
	explosion_sprite.modulate = Color(1.0, 1.0, 1.0, opacidade_explosao)
	explosion_sprite.position = deslocamento_explosao
	explosion_sprite.hide()
	attack_area.deactivate()
	contact_area.collision_layer = 0
	contact_area.collision_mask = 4
	contact_area.monitoring = false
	_update_body_hitbox()
	var player := _get_player()
	_set_facing(player != null and player.global_position.x < global_position.x)
	_set_collision_enabled(false)
	animated_sprite.play(&"start")
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	if battle_stopped or state == State.DEAD:
		return

	_apply_gravity(delta)
	if damage_protection_timer > 0.0:
		damage_protection_timer = maxf(damage_protection_timer - delta, 0.0)
		if damage_protection_timer <= 0.0:
			accepted_hits_before_protection = 0
	if phase == CombatPhase.FASE_2 and state not in [State.DEATH, State.DEAD]:
		runattack_timer = maxf(runattack_timer - delta, 0.0)
	match state:
		State.START, State.PHASE_TRANSITION, State.DEATH:
			velocity.x = 0.0
			move_and_slide()
		State.ATTACK, State.ATTACK2, State.HURT:
			velocity.x = 0.0
			move_and_slide()
		State.RUN_ATTACK:
			_process_runattack()
		State.IDLE, State.WALK:
			_process_combat_movement(delta)
		_:
			velocity.x = 0.0
			move_and_slide()


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0


func _process_combat_movement(delta: float) -> void:
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	var player := _get_player()
	if player == null:
		velocity.x = 0.0
		_set_state_animation(State.IDLE, &"idle")
		move_and_slide()
		return

	var offset := player.global_position - global_position
	var distance_x := absf(offset.x)
	if distance_x > 2.0:
		_set_facing(offset.x < 0.0)

	var player_in_attack_range := (
		distance_x <= alcance_ataque
		and _get_vertical_gap_to_player(player) <= tolerancia_vertical_ataque
	)
	if (
		phase == CombatPhase.FASE_2
		and runattack_timer <= 0.0
		and player_in_attack_range
	):
		_begin_attack(&"runattack_fase2")
		move_and_slide()
		return

	if attack_cooldown <= 0.0 and player_in_attack_range:
		_start_weighted_attack()
		move_and_slide()
		return

	if distance_x > distancia_parada and not player_in_attack_range:
		velocity.x = signf(offset.x) * velocidade_caminhada
		_set_state_animation(State.WALK, &"walk")
	else:
		velocity.x = 0.0
		_set_state_animation(State.IDLE, &"idle")
	move_and_slide()


func _start_weighted_attack() -> void:
	var choices: Array[Dictionary] = []
	if phase == CombatPhase.FASE_1:
		choices = [
			{ "animation": &"attack", "weight": peso_attack_fase1 },
			{ "animation": &"attack2", "weight": peso_attack2_fase1 }
		]
	else:
		choices = [
			{ "animation": &"attack_fase2", "weight": peso_attack_fase2 },
			{ "animation": &"attack2_fase2", "weight": peso_attack2_fase2 }
		]

	var total_weight := 0.0
	for choice in choices:
		total_weight += maxf(float(choice["weight"]), 0.0)
	if total_weight <= 0.0:
		attack_cooldown = _next_attack_interval()
		return

	var roll := randf() * total_weight
	for choice in choices:
		roll -= maxf(float(choice["weight"]), 0.0)
		if roll < 0.0:
			_begin_attack(StringName(choice["animation"]))
			return
	_begin_attack(StringName(choices.back()["animation"]))

func _begin_attack(animation_name: StringName) -> void:
	attack_area.deactivate()
	if animation_name == &"runattack_fase2":
		state = State.RUN_ATTACK
		run_travelled = 0.0
		run_direction = -1.0 if facing_left else 1.0
		runattack_timer = intervalo_runattack
		velocity.x = 0.0
		attack_area.begin_attack(
			animation_name,
			dano_runattack,
			runattack_quadro_inicial,
			runattack_quadro_final,
			tamanho_hitbox_runattack
		)
		animated_sprite.play(&"runattack_fase2")
		attack_area.update_frame(animated_sprite.frame)
		return

	if animation_name in [&"attack", &"attack_fase2"]:
		state = State.ATTACK
		var first := attack_fase1_quadro_inicial if phase == CombatPhase.FASE_1 else attack_fase2_quadro_inicial
		var last := attack_fase1_quadro_final if phase == CombatPhase.FASE_1 else attack_fase2_quadro_final
		var hitbox_size := tamanho_hitbox_attack_fase1 if phase == CombatPhase.FASE_1 else tamanho_hitbox_attack_fase2
		attack_area.begin_attack(animation_name, dano_attack, first, last, hitbox_size)
	else:
		state = State.ATTACK2
		var first := attack2_fase1_quadro_inicial if phase == CombatPhase.FASE_1 else attack2_fase2_quadro_inicial
		var last := attack2_fase1_quadro_final if phase == CombatPhase.FASE_1 else attack2_fase2_quadro_final
		var hitbox_size := tamanho_hitbox_attack2_fase1 if phase == CombatPhase.FASE_1 else tamanho_hitbox_attack2_fase2
		attack_area.begin_attack(animation_name, dano_attack2, first, last, hitbox_size)
	velocity.x = 0.0
	animated_sprite.play(animation_name)
	attack_area.update_frame(animated_sprite.frame)


func _process_runattack() -> void:
	var frame := animated_sprite.frame
	if frame < runattack_quadro_inicial:
		velocity.x = 0.0
		attack_area.update_frame(frame)
		move_and_slide()
		return

	var player := _get_player()
	if player != null:
		var dx := player.global_position.x - global_position.x
		if absf(dx) > 24.0:
			run_direction = signf(dx)
			_set_facing(run_direction < 0.0)

	velocity.x = run_direction * velocidade_runattack
	move_and_slide()
	run_travelled += absf(get_last_motion().x)
	if run_travelled >= distancia_maxima_runattack:
		_finish_action()


func _on_frame_changed() -> void:
	if state == State.PHASE_TRANSITION and animated_sprite.animation == &"morte":
		if animated_sprite.frame == DEATH_EXPLOSION_FRAME and not transition_explosion_played:
			transition_explosion_played = true
			_play_transition_explosion()
	attack_area.update_frame(animated_sprite.frame)


func _on_attack_area_player_hit(_player: Node2D) -> void:
	if state == State.RUN_ATTACK:
		_finish_action()


func _on_contact_area_body_entered(body: Node2D) -> void:
	if state in [State.START, State.PHASE_TRANSITION, State.DEATH, State.DEAD] or battle_stopped:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	body.call("take_damage", dano_contato, self)


func take_damage(amount: int = 1, _attacker: Node2D = null) -> void:
	if amount <= 0 or state in [State.START, State.PHASE_TRANSITION, State.DEATH, State.DEAD] or battle_stopped:
		return
	if damage_protection_timer > 0.0:
		return
	var should_play_hurt := accepted_hits_before_protection == 0
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	accepted_hits_before_protection += 1
	if accepted_hits_before_protection >= 2:
		accepted_hits_before_protection = 0
		damage_protection_timer = intervalo_protecao_apos_dois_golpes
	if health == 0:
		if phase == CombatPhase.FASE_1:
			_begin_phase_transition()
		else:
			_begin_final_death()
		return

	if should_play_hurt:
		state = State.HURT
		velocity.x = 0.0
		attack_area.deactivate()
		animated_sprite.play(_phase_animation(&"hurt"))


func _begin_phase_transition() -> void:
	state = State.PHASE_TRANSITION
	velocity = Vector2.ZERO
	transition_explosion_played = false
	attack_area.deactivate()
	_set_collision_enabled(false)
	animated_sprite.play(&"morte")


func _start_phase2() -> void:
	phase = CombatPhase.FASE_2
	health = vida_fase2
	max_health = vida_fase2
	attack_cooldown = atraso_ataque_inicial
	runattack_timer = intervalo_runattack
	damage_protection_timer = 0.0
	accepted_hits_before_protection = 0
	state = State.IDLE
	_set_collision_enabled(true)
	phase_changed.emit(2)
	health_changed.emit(health, max_health)
	animated_sprite.play(&"idle_fase2")


func _begin_final_death() -> void:
	state = State.DEATH
	velocity = Vector2.ZERO
	attack_area.deactivate()
	_set_collision_enabled(false)
	died.emit()
	animated_sprite.play(&"morte_fase2")


func _finish_action() -> void:
	if state != State.ATTACK and state != State.ATTACK2 and state != State.RUN_ATTACK:
		return
	state = State.IDLE
	velocity.x = 0.0
	attack_area.deactivate()
	attack_cooldown = _next_attack_interval()
	animated_sprite.play(_phase_animation(&"idle"))


func _on_animation_finished() -> void:
	match state:
		State.START:
			if animated_sprite.animation == &"start":
				state = State.IDLE
				attack_cooldown = atraso_ataque_inicial
				_set_collision_enabled(true)
				animated_sprite.play(&"idle")
		State.ATTACK, State.ATTACK2, State.RUN_ATTACK:
			_finish_action()
		State.HURT:
			state = State.IDLE
			attack_cooldown = _next_attack_interval()
			animated_sprite.play(_phase_animation(&"idle"))
		State.PHASE_TRANSITION:
			if animated_sprite.animation == &"morte":
				_start_phase2()
		State.DEATH:
			if animated_sprite.animation == &"morte_fase2":
				state = State.DEAD
				queue_free()


func _on_explosion_finished() -> void:
	explosion_sprite.hide()


func _play_transition_explosion() -> void:
	explosion_sprite.modulate = Color(1.0, 1.0, 1.0, opacidade_explosao)
	explosion_sprite.position = deslocamento_explosao
	explosion_sprite.show()
	explosion_sprite.play(&"explosão")


func _on_animation_changed() -> void:
	_update_body_hitbox()


func _update_body_hitbox() -> void:
	if _body_rectangle == null:
		return
	body_collision.position = posicao_hitbox_corpo
	contact_shape.position = posicao_hitbox_corpo
	if animated_sprite.animation in [&"morte", &"morte_fase2"]:
		return

	var size := tamanho_corpo_idle_fase1
	if phase == CombatPhase.FASE_2:
		size = tamanho_corpo_idle_fase2
	if state in [State.ATTACK, State.ATTACK2, State.RUN_ATTACK]:
		size = tamanho_corpo_ataque_fase1 if phase == CombatPhase.FASE_1 else tamanho_corpo_ataque_fase2
	elif state == State.HURT:
		size = tamanho_corpo_hurt_fase1 if phase == CombatPhase.FASE_1 else tamanho_corpo_hurt_fase2
	_body_rectangle.size = size
	(contact_shape.shape as RectangleShape2D).size = size


func _set_facing(look_left: bool) -> void:
	facing_left = look_left
	animated_sprite.flip_h = look_left
	attack_area.set_facing(look_left, deslocamento_hitbox_ofensiva)


func _set_state_animation(next_state: State, base_animation: StringName) -> void:
	state = next_state
	var animation_name := _phase_animation(base_animation)
	if animated_sprite.animation != animation_name:
		animated_sprite.play(animation_name)


func _phase_animation(base_animation: StringName) -> StringName:
	if phase == CombatPhase.FASE_2:
		return StringName("%s_fase2" % base_animation)
	return base_animation


func _set_collision_enabled(enabled: bool) -> void:
	# Na morte, mantém a colisão com o cenário para o chefe continuar apoiado no chão.
	body_collision.set_deferred("disabled", false)
	collision_layer = 8 if enabled else 0
	collision_mask = 1
	contact_area.set_deferred("monitoring", enabled)


func _get_vertical_gap_to_player(player: Node2D) -> float:
	var player_shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if player_shape == null or player_shape.shape == null or _body_rectangle == null:
		return absf(player.global_position.y - body_collision.global_position.y)
	var player_half_height := player_shape.shape.get_rect().size.y * absf(player_shape.global_scale.y) * 0.5
	var boss_half_height := _body_rectangle.size.y * absf(body_collision.global_scale.y) * 0.5
	var center_distance := absf(player_shape.global_position.y - body_collision.global_position.y)
	return maxf(center_distance - player_half_height - boss_half_height, 0.0)


func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _next_attack_interval() -> float:
	return randf_range(minf(intervalo_ataque_min, intervalo_ataque_max), maxf(intervalo_ataque_min, intervalo_ataque_max))


func stop_battle() -> void:
	battle_stopped = true
	state = State.DEAD
	velocity = Vector2.ZERO
	attack_area.deactivate()
	_set_collision_enabled(false)
	animated_sprite.pause()
	explosion_sprite.pause()
	set_physics_process(false)
