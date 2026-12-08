class_name InimigoBossFinal
extends CharacterBody2D

enum State { START, IDLE, WALK, ATTACK, ATTACK2, PHASE_TRANSITION, RUN_ATTACK, DEATH, DEAD }
enum CombatPhase { FASE_1, FASE_2 }
enum AttackSequenceState { INITIAL, AFTER_ATTACK, FORCE_ATTACK2 }

const DEATH_EXPLOSION_FRAME := 35
const DAMAGE_FLASH_DURATION := 0.12
const HIT_FLASH_SHADER := preload("res://Shaders/hit_flash.gdshader")
const SFX_ROAR_START: AudioStream = preload("res://Sound Effects/roar_inicio.mp3")
const SFX_ATTACK_1: AudioStream = preload("res://Sound Effects/somataque1.mp3")
const SFX_ATTACK_2: AudioStream = preload("res://Sound Effects/somataque2.mp3")
const SFX_RUNNING: AudioStream = preload("res://Sound Effects/running.mp3")
const SFX_PHASE_2: AudioStream = preload("res://Sound Effects/roar_fase2.mp3")
const SFX_FINAL_DEATH: AudioStream = preload("res://Sound Effects/morreudevez.mp3")
const START_TAUNT_AUDIO_FRAME := 3
const START_TAUNT_AUDIO_END_FRAME := 15
const ATTACK_AUDIO_START_FRAME := 7
const ATTACK_AUDIO_END_FRAME := 12

@export_group("Vida e dano")
@export_range(1, 100, 1) var vida_fase1 := 30
@export_range(1, 100, 1) var vida_fase2 := 40
@export_range(0, 100, 1) var dano_attack := 2
@export_range(0, 100, 1) var dano_attack2 := 1
@export_range(0, 100, 1) var dano_runattack := 1
@export_range(0, 10, 1) var dano_contato := 1
@export_group("Inicializacao")
@export_enum("Fase 1", "Fase 2") var fase_inicial: int = CombatPhase.FASE_1

@export_group("Probabilidades dos ataques normais")
@export_range(0.0, 1.0, 0.001) var chance_attack_inicial := 2.0 / 3.0
@export_range(0.0, 1.0, 0.01) var chance_attack_apos_attack := 0.5
@export_group("Alcance dos ataques normais")
@export_range(0.0, 200.0, 1.0, "suffix:px") var alcance_adicional_hitboxes_normais := 0.0
@export_group("Intervalo entre ataques")
@export_range(0.0, 10.0, 0.05, "suffix:s") var intervalo_ataque_min := 0.35
@export_range(0.0, 10.0, 0.05, "suffix:s") var intervalo_ataque_max := 0.65
@export_range(0.0, 10.0, 0.05, "suffix:s") var atraso_ataque_inicial := 0.0

@export_group("Movimento")
@export_range(0.0, 600.0, 1.0, "suffix:px/s") var velocidade_caminhada := 90.0
@export_range(0.0, 600.0, 1.0, "suffix:px/s") var velocidade_runattack := 260.0
@export_range(0.0, 1000.0, 1.0, "suffix:px") var distancia_maxima_runattack := 340.0
@export_range(0.0, 300.0, 1.0, "suffix:px") var distancia_parada := 100.0
@export_range(0.0, 600.0, 1.0, "suffix:px") var alcance_ataque := 185.0
@export_range(0.0, 300.0, 1.0, "suffix:px") var tolerancia_vertical_ataque := 95.0

@export_group("Quadros de ativacao das hitboxes")
@export_range(0, 15, 1) var attack_fase1_quadro_inicial := 8
@export_range(0, 15, 1) var attack_fase1_quadro_final := 11
@export_range(0, 13, 1) var attack2_fase1_quadro_inicial := 8
@export_range(0, 13, 1) var attack2_fase1_quadro_final := 11
@export_range(0, 15, 1) var attack_fase2_quadro_inicial := 7
@export_range(0, 15, 1) var attack_fase2_quadro_final := 10
@export_range(0, 13, 1) var attack2_fase2_quadro_inicial := 8
@export_range(0, 13, 1) var attack2_fase2_quadro_final := 11
@export_range(0, 24, 1) var runattack_quadro_inicial := 12
@export_range(0, 24, 1) var runattack_quadro_final := 27

@export_group("Hitboxes do corpo")
@export var ajuste_hitbox_corpo := Vector2.ZERO
@export var tamanho_corpo_idle_fase1 := Vector2(74.0, 78.0)
@export var tamanho_corpo_ataque_fase1 := Vector2(74.0, 78.0)
@export var tamanho_corpo_idle_fase2 := Vector2(78.0, 82.0)
@export var tamanho_corpo_ataque_fase2 := Vector2(78.0, 82.0)

@export_group("Colisão física (Box)")
@export var tamanho_box_corporal := Vector2(46.0, 64.0)

@export_group("Hitboxes ofensivas")
# Alcances medidos pela borda visivel dos quadros ativos de cada animacao.
@export var tamanho_hitbox_attack_fase1 := Vector2(84.0, 88.0)
@export var tamanho_hitbox_attack2_fase1 := Vector2(67.0, 88.0)
@export var tamanho_hitbox_attack_fase2 := Vector2(84.0, 88.0)
@export var tamanho_hitbox_attack2_fase2 := Vector2(67.0, 88.0)

@export_group("Efeito da transicao")
@export_range(0.0, 1.0, 0.01) var opacidade_explosao := 0.25
@export var deslocamento_explosao := Vector2(0.0, -66.0)
@export_group("Audio")
# A velocidade continua ajustavel; o clipe curto repete durante toda a investida.
@export_range(1.0, 4.0, 0.05) var velocidade_audio_corrida := 1.5
@export_subgroup("Volume por efeito")
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_roar_inicio_db := -6.0
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_ataque1_db := -6.0
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_ataque2_db := -6.0
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_running_db := -6.0
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_roar_fase2_db := -6.0
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_morte_final_db := -6.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_area: BossFinalHitbox = $AnimatedSprite2D/AttackArea
@onready var attack_shape: CollisionShape2D = $AnimatedSprite2D/AttackArea/AttackShape
@onready var run_attack_shape: CollisionShape2D = $AnimatedSprite2D/AttackArea/RunAttackShape
@onready var contact_area: Area2D = $ContactArea
@onready var contact_shape: CollisionShape2D = $ContactArea/ContactShape
@onready var damage_receiver_area: Area2D = $DamageReceiverArea
@onready var damage_receiver_shape: CollisionShape2D = $DamageReceiverArea/DamageReceiverShape
@onready var explosion_sprite: AnimatedSprite2D = $ExplosionSprite
@onready var voice_audio: AudioStreamPlayer = $AudioVoice
@onready var combat_audio: AudioStreamPlayer = $AudioCombat

var health := 30.0
var max_health := 30.0
var phase: CombatPhase = CombatPhase.FASE_1
var state: State = State.START
var facing_left := true
var attack_cooldown := 0.0
var attack_sequence_state: AttackSequenceState = AttackSequenceState.INITIAL
var ataques_normais_fase2 := 0
var run_travelled := 0.0
var run_direction := 1.0
var transition_explosion_played := false
var battle_stopped := false
var _body_rectangle: RectangleShape2D
var _contact_rectangle: RectangleShape2D
var _damage_receiver_rectangle: RectangleShape2D
var _frame_foot_anchor_cache: Dictionary = {}
var damage_flash_material: ShaderMaterial
var damage_flash_tween: Tween
var _run_audio_started := false
var _run_prepare_audio_active := false
var _start_taunt_audio_started := false
var _attack_audio_started := false
var _attack_audio_active := false
var _attack_audio_animation: StringName = &""
var _final_death_audio_started := false
var _running_loop_stream: AudioStreamMP3

signal health_changed(current_health: float, maximum_health: float)
signal phase_changed(phase_number: int)
signal phase_transition_impact(shake_duration: float)
signal died


func _ready() -> void:
	add_to_group("inimigo")
	add_to_group("chefe_final")
	collision_layer = 8
	collision_mask = 1
	_setup_damage_flash()
	var source_running_stream := SFX_RUNNING as AudioStreamMP3
	if source_running_stream != null:
		_running_loop_stream = source_running_stream.duplicate() as AudioStreamMP3
		if _running_loop_stream != null:
			_running_loop_stream.loop = true
			_running_loop_stream.loop_offset = 0.0
	health = vida_fase1
	max_health = vida_fase1
	attack_cooldown = atraso_ataque_inicial

	var source_shape := body_collision.shape as RectangleShape2D
	if source_shape != null:
		_body_rectangle = source_shape.duplicate() as RectangleShape2D
		body_collision.shape = _body_rectangle
	var source_contact_shape := contact_shape.shape as RectangleShape2D
	if source_contact_shape != null:
		_contact_rectangle = source_contact_shape.duplicate() as RectangleShape2D
		contact_shape.shape = _contact_rectangle
	var source_damage_receiver_shape := damage_receiver_shape.shape as RectangleShape2D
	if source_damage_receiver_shape != null:
		_damage_receiver_rectangle = source_damage_receiver_shape.duplicate() as RectangleShape2D
		damage_receiver_shape.shape = _damage_receiver_rectangle

	# Estas animações são ações completas. Os estados de repouso e caminhada repetem.
	for animation_name in [
		&"start", &"attack", &"attack2", &"morte", &"explosão",
		&"attack_fase2", &"attack2_fase2", &"morte_fase2", &"runattack_fase2"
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
	damage_receiver_area.add_to_group("enemy_damage_receiver")
	explosion_sprite.animation_finished.connect(_on_explosion_finished)
	explosion_sprite.modulate = Color(1.0, 1.0, 1.0, opacidade_explosao)
	explosion_sprite.position = deslocamento_explosao
	# Mantem o efeito na camada do boss, mas desenha-o antes do sprite principal.
	# Um z_index menor que o da arena colocava a explosao atras do cenario inteiro.
	explosion_sprite.z_index = animated_sprite.z_index
	move_child(explosion_sprite, animated_sprite.get_index())
	explosion_sprite.hide()
	attack_area.deactivate()
	contact_area.collision_layer = 0
	contact_area.collision_mask = 4
	contact_area.monitoring = false
	_update_body_hitbox()
	var player := _get_player()
	_set_facing(player != null and player.global_position.x < global_position.x)
	if fase_inicial == CombatPhase.FASE_2:
		phase = CombatPhase.FASE_2
		health = vida_fase2
		max_health = vida_fase2
		_begin_phase_transition()
	else:
		_set_collision_enabled(false)
		animated_sprite.play(&"start")
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	if battle_stopped or state == State.DEAD:
		return

	_update_body_hitbox()
	_apply_gravity(delta)
	match state:
		State.START, State.PHASE_TRANSITION, State.DEATH:
			velocity.x = 0.0
			move_and_slide()
		State.ATTACK, State.ATTACK2:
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


func _setup_damage_flash() -> void:
	damage_flash_material = ShaderMaterial.new()
	damage_flash_material.shader = HIT_FLASH_SHADER
	damage_flash_material.set_shader_parameter("flash_amount", 0.0)
	animated_sprite.material = damage_flash_material


func _flash_white() -> void:
	if damage_flash_material == null:
		return
	if damage_flash_tween != null and damage_flash_tween.is_running():
		damage_flash_tween.kill()
	damage_flash_material.set_shader_parameter("flash_amount", 1.0)
	damage_flash_tween = create_tween()
	damage_flash_tween.tween_method(_set_damage_flash, 1.0, 0.0, DAMAGE_FLASH_DURATION)


func _set_damage_flash(amount: float) -> void:
	if damage_flash_material != null:
		damage_flash_material.set_shader_parameter("flash_amount", amount)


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

	var player_in_attack_range := _player_is_in_attack_range(player)
	if phase == CombatPhase.FASE_2 and ataques_normais_fase2 >= 3 and player_in_attack_range:
		_begin_attack(&"runattack_fase2")
		move_and_slide()
		return

	if attack_cooldown <= 0.0 and player_in_attack_range:
		_start_normal_attack()
		move_and_slide()
		return

	if distance_x > distancia_parada and not player_in_attack_range:
		velocity.x = signf(offset.x) * velocidade_caminhada
		_set_state_animation(State.WALK, &"walk")
	else:
		velocity.x = 0.0
		_set_state_animation(State.IDLE, &"idle")
	move_and_slide()


func _player_is_in_attack_range(player: Node2D) -> bool:
	return (
		absf(player.global_position.x - global_position.x) <= alcance_ataque
		and _get_vertical_gap_to_player(player) <= tolerancia_vertical_ataque
	)


func _start_normal_attack() -> void:
	_begin_attack(_choose_normal_attack())


func _choose_normal_attack(roll: float = -1.0) -> StringName:
	if roll < 0.0:
		roll = randf()
	else:
		roll = clampf(roll, 0.0, 0.999999)

	var choose_attack := false
	match attack_sequence_state:
		AttackSequenceState.INITIAL:
			choose_attack = roll < clampf(chance_attack_inicial, 0.0, 1.0)
			attack_sequence_state = AttackSequenceState.AFTER_ATTACK if choose_attack else AttackSequenceState.INITIAL
		AttackSequenceState.AFTER_ATTACK:
			choose_attack = roll < clampf(chance_attack_apos_attack, 0.0, 1.0)
			attack_sequence_state = AttackSequenceState.FORCE_ATTACK2 if choose_attack else AttackSequenceState.INITIAL
		AttackSequenceState.FORCE_ATTACK2:
			attack_sequence_state = AttackSequenceState.INITIAL
			return _phase_animation(&"attack2")
		_:
			attack_sequence_state = AttackSequenceState.INITIAL
			choose_attack = roll < clampf(chance_attack_inicial, 0.0, 1.0)
			attack_sequence_state = AttackSequenceState.AFTER_ATTACK if choose_attack else AttackSequenceState.INITIAL

	return _phase_animation(&"attack" if choose_attack else &"attack2")


func _normal_hitbox_with_added_reach(base_size: Vector2) -> Vector2:
	var horizontal_scale := maxf(absf(attack_shape.global_scale.x), 0.001)
	return Vector2(base_size.x + alcance_adicional_hitboxes_normais / horizontal_scale, base_size.y)


func _begin_attack(animation_name: StringName) -> void:
	attack_area.deactivate()
	if animation_name == &"runattack_fase2":
		state = State.RUN_ATTACK
		run_travelled = 0.0
		run_direction = -1.0 if facing_left else 1.0
		attack_sequence_state = AttackSequenceState.INITIAL
		velocity.x = 0.0
		_update_body_hitbox()
		var runattack_shape_size := _get_interaction_body_size()
		attack_area.begin_attack(
			animation_name,
			dano_runattack,
			runattack_quadro_inicial,
			runattack_quadro_final,
			runattack_shape_size
		)
		animated_sprite.play(&"runattack_fase2")
		_update_body_hitbox()
		attack_area.update_frame(animated_sprite.frame)
		return

	if animation_name in [&"attack", &"attack_fase2"]:
		state = State.ATTACK
		if phase == CombatPhase.FASE_2:
			ataques_normais_fase2 += 1
		var first := attack_fase1_quadro_inicial if phase == CombatPhase.FASE_1 else attack_fase2_quadro_inicial
		var last := attack_fase1_quadro_final if phase == CombatPhase.FASE_1 else attack_fase2_quadro_final
		var base_size := tamanho_hitbox_attack_fase1 if phase == CombatPhase.FASE_1 else tamanho_hitbox_attack_fase2
		var hitbox_size := _normal_hitbox_with_added_reach(base_size)
		attack_area.begin_attack(animation_name, dano_attack, first, last, hitbox_size)
	else:
		state = State.ATTACK2
		if phase == CombatPhase.FASE_2:
			ataques_normais_fase2 += 1
		var first := attack2_fase1_quadro_inicial if phase == CombatPhase.FASE_1 else attack2_fase2_quadro_inicial
		var last := attack2_fase1_quadro_final if phase == CombatPhase.FASE_1 else attack2_fase2_quadro_final
		var base_size := tamanho_hitbox_attack2_fase1 if phase == CombatPhase.FASE_1 else tamanho_hitbox_attack2_fase2
		var hitbox_size := _normal_hitbox_with_added_reach(base_size)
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
	if not _run_audio_started:
		_run_audio_started = true
		_run_prepare_audio_active = false
		voice_audio.stop()
		_play_run_loop_audio()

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
	_update_frame_synchronized_audio()
	if state == State.PHASE_TRANSITION and animated_sprite.animation == &"morte":
		if animated_sprite.frame == DEATH_EXPLOSION_FRAME and not transition_explosion_played:
			transition_explosion_played = true
			_play_transition_explosion()
			_play_voice_audio(SFX_PHASE_2, volume_roar_fase2_db)
			phase_transition_impact.emit(_get_remaining_animation_duration())
	_update_body_hitbox()
	attack_area.update_frame(animated_sprite.frame)


func _update_frame_synchronized_audio() -> void:
	var animation_name := animated_sprite.animation
	var frame := animated_sprite.frame
	# Fim exclusivo: o audio para assim que o sprite entra no frame final indicado.
	if state == State.START and animation_name == &"start":
		if frame == START_TAUNT_AUDIO_FRAME and not _start_taunt_audio_started:
			_start_taunt_audio_started = true
			_play_voice_audio(SFX_ROAR_START, volume_roar_inicio_db)
		elif frame >= START_TAUNT_AUDIO_END_FRAME and _start_taunt_audio_started:
			_start_taunt_audio_started = false
			voice_audio.stop()

	var attack_audio: AudioStream
	if animation_name in [&"attack", &"attack_fase2"]:
		attack_audio = SFX_ATTACK_1
	elif animation_name in [&"attack2", &"attack2_fase2"]:
		attack_audio = SFX_ATTACK_2
	if attack_audio == null or state not in [State.ATTACK, State.ATTACK2]:
		return
	if frame == ATTACK_AUDIO_START_FRAME and not _attack_audio_started:
		_attack_audio_started = true
		_attack_audio_active = true
		var attack_volume_db := volume_ataque1_db if animation_name in [&"attack", &"attack_fase2"] else volume_ataque2_db
		_play_combat_audio(attack_audio, 1.0, attack_volume_db)
	elif frame >= ATTACK_AUDIO_END_FRAME and _attack_audio_active:
		_attack_audio_active = false
		combat_audio.stop()
		combat_audio.pitch_scale = 1.0


func _get_remaining_animation_duration() -> float:
	var frames := animated_sprite.sprite_frames
	var animation_name := animated_sprite.animation
	var frame_count := frames.get_frame_count(animation_name)
	var playback_speed := frames.get_animation_speed(animation_name) * absf(animated_sprite.speed_scale)
	if frame_count <= 0 or playback_speed <= 0.0:
		return 0.0

	var current_frame := clampi(animated_sprite.frame, 0, frame_count - 1)
	var remaining_frame_duration := frames.get_frame_duration(animation_name, current_frame)
	remaining_frame_duration *= 1.0 - clampf(animated_sprite.frame_progress, 0.0, 1.0)
	for frame_index in range(current_frame + 1, frame_count):
		remaining_frame_duration += frames.get_frame_duration(animation_name, frame_index)
	return remaining_frame_duration / playback_speed


func _on_attack_area_player_hit(_player: Node2D) -> void:
	if state == State.RUN_ATTACK:
		_finish_action()


func _on_contact_area_body_entered(body: Node2D) -> void:
	if state in [State.START, State.PHASE_TRANSITION, State.DEATH, State.DEAD] or battle_stopped:
		return
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	body.call("take_damage", dano_contato, self)


func take_damage(amount: float = 1.0, _attacker: Node2D = null) -> void:
	if amount <= 0 or state in [State.START, State.PHASE_TRANSITION, State.DEATH, State.DEAD] or battle_stopped:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	_flash_white()
	if is_zero_approx(health):
		if phase == CombatPhase.FASE_1:
			_begin_phase_transition()
		else:
			_begin_final_death()
		return

func _begin_phase_transition() -> void:
	state = State.PHASE_TRANSITION
	velocity = Vector2.ZERO
	transition_explosion_played = false
	_stop_boss_audio()
	attack_area.deactivate()
	_set_collision_enabled(false)
	animated_sprite.play(&"morte")


func _start_phase2() -> void:
	phase = CombatPhase.FASE_2
	health = vida_fase2
	max_health = vida_fase2
	attack_cooldown = atraso_ataque_inicial
	attack_sequence_state = AttackSequenceState.INITIAL
	ataques_normais_fase2 = 0
	state = State.IDLE
	_set_collision_enabled(true)
	phase_changed.emit(2)
	health_changed.emit(health, max_health)
	animated_sprite.play(&"idle_fase2")


func _begin_final_death() -> void:
	if state in [State.DEATH, State.DEAD]:
		return
	state = State.DEATH
	velocity = Vector2.ZERO
	_stop_boss_audio()
	_play_final_death_audio()
	attack_area.deactivate()
	_set_collision_enabled(false)
	died.emit()
	animated_sprite.play(&"morte_fase2")


func _finish_action() -> void:
	if state != State.ATTACK and state != State.ATTACK2 and state != State.RUN_ATTACK:
		return
	var finished_runattack := state == State.RUN_ATTACK
	combat_audio.stop()
	combat_audio.pitch_scale = 1.0
	_run_audio_started = false
	_run_prepare_audio_active = false
	_attack_audio_active = false
	_attack_audio_started = false
	state = State.IDLE
	velocity.x = 0.0
	attack_area.deactivate()
	if finished_runattack:
		ataques_normais_fase2 = 0
		attack_sequence_state = AttackSequenceState.INITIAL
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
	var deslocamento_horizontal := 10.0 if not facing_left else -10.0
	explosion_sprite.position = deslocamento_explosao + Vector2(deslocamento_horizontal, 0.0)
	explosion_sprite.show()
	explosion_sprite.play(&"explosão")


func _on_animation_changed() -> void:
	_align_sprite_animation_anchor()
	_update_body_hitbox()
	_sync_animation_audio(animated_sprite.animation)


func _sync_animation_audio(animation_name: StringName) -> void:
	if _start_taunt_audio_started and animation_name != &"start":
		_start_taunt_audio_started = false
		voice_audio.stop()
	if _run_prepare_audio_active and animation_name != &"runattack_fase2":
		_run_prepare_audio_active = false
		voice_audio.stop()
	if _attack_audio_active and animation_name != _attack_audio_animation:
		_attack_audio_active = false
		combat_audio.stop()
		combat_audio.pitch_scale = 1.0
	if _run_audio_started and animation_name != &"runattack_fase2":
		_run_audio_started = false
		combat_audio.stop()
		combat_audio.pitch_scale = 1.0
	if animation_name not in [&"attack", &"attack_fase2", &"attack2", &"attack2_fase2"]:
		_attack_audio_started = false
		_attack_audio_animation = &""
	else:
		_attack_audio_started = false
		_attack_audio_animation = animation_name
	if animation_name != &"start":
		_start_taunt_audio_started = false
	if animation_name != &"runattack_fase2":
		_run_prepare_audio_active = false
	match animation_name:
		&"start":
			_start_taunt_audio_started = false
		&"runattack_fase2":
			_run_audio_started = false
			combat_audio.stop()
			combat_audio.pitch_scale = 1.0
			_run_prepare_audio_active = true
			_play_voice_audio(SFX_ROAR_START, volume_roar_inicio_db)


func _play_voice_audio(stream: AudioStream, volume_db: float = 0.0) -> void:
	voice_audio.stop()
	voice_audio.stream = stream
	voice_audio.pitch_scale = 1.0
	voice_audio.volume_db = volume_db
	voice_audio.play()


func _play_combat_audio(stream: AudioStream, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	voice_audio.stop()
	combat_audio.stop()
	combat_audio.stream = stream
	combat_audio.pitch_scale = pitch_scale
	combat_audio.volume_db = volume_db
	combat_audio.play()


func _play_run_loop_audio() -> void:
	voice_audio.stop()
	combat_audio.stop()
	combat_audio.stream = _running_loop_stream if _running_loop_stream != null else SFX_RUNNING
	combat_audio.pitch_scale = velocidade_audio_corrida
	combat_audio.volume_db = volume_running_db
	combat_audio.play()


func _stop_boss_audio() -> void:
	voice_audio.stop()
	combat_audio.stop()
	combat_audio.pitch_scale = 1.0
	voice_audio.volume_db = 0.0
	combat_audio.volume_db = 0.0
	_run_audio_started = false
	_run_prepare_audio_active = false
	_start_taunt_audio_started = false
	_attack_audio_started = false
	_attack_audio_active = false
	_attack_audio_animation = &""


func _play_final_death_audio() -> void:
	if _final_death_audio_started:
		return
	_final_death_audio_started = true
	voice_audio.stream = SFX_FINAL_DEATH
	voice_audio.pitch_scale = 1.0
	voice_audio.volume_db = volume_morte_final_db
	var audio_owner := get_tree().current_scene
	if audio_owner == null or audio_owner == self:
		audio_owner = get_parent()
	if audio_owner != null and audio_owner != self:
		remove_child(voice_audio)
		voice_audio.name = "BossFinalDeathAudio"
		voice_audio.owner = null
		audio_owner.add_child(voice_audio)
		voice_audio.finished.connect(voice_audio.queue_free, CONNECT_ONE_SHOT)
	voice_audio.play()


func _align_sprite_animation_anchor() -> void:
	var animation_name := animated_sprite.animation
	if (
		animated_sprite.sprite_frames == null
		or not animated_sprite.sprite_frames.has_animation(animation_name)
		or not animated_sprite.sprite_frames.has_animation(&"idle")
	):
		return
	# Aplica um offset fixo por animação com base no primeiro quadro. Os demais
	# quadros mantêm seu movimento original, e as áreas acompanham o pé atual.
	var reference_anchor := _get_unshifted_frame_foot_anchor(&"idle", 0)
	var animation_anchor := _get_unshifted_frame_foot_anchor(animation_name, 0)
	animated_sprite.offset = reference_anchor - animation_anchor


func _update_body_hitbox() -> void:
	if _body_rectangle == null:
		return
	if animated_sprite.animation in [&"morte", &"morte_fase2"]:
		return

	var interaction_size := _get_interaction_body_size()
	_body_rectangle.size = tamanho_box_corporal
	_contact_rectangle.size = tamanho_box_corporal
	var facing_offset := -1.0 if animated_sprite.flip_h else 1.0
	contact_shape.position = Vector2(
		ajuste_hitbox_corpo.x * facing_offset,
		-tamanho_box_corporal.y * 0.5 + ajuste_hitbox_corpo.y
	)
	var stable_anchor := _get_unshifted_frame_foot_anchor(&"idle", 0)
	var stable_contact_transform := animated_sprite.transform
	stable_contact_transform.origin = animated_sprite.transform * stable_anchor
	contact_area.transform = stable_contact_transform
	# A espada do jogador antes detectava o CharacterBody usando a mesma forma
	# da Box. Mantém essa área de dano separada e espelhada na hitbox corporal
	# original, sem aumentar a colisão física reduzida.
	_damage_receiver_rectangle.size = tamanho_box_corporal
	damage_receiver_area.global_transform = contact_shape.global_transform
	var frame_anchor := _get_frame_foot_anchor()
	attack_area.position = frame_anchor
	attack_area.set_facing(animated_sprite.flip_h)
	var body_transform := animated_sprite.transform
	body_transform.origin = animated_sprite.transform * (
		stable_anchor + Vector2(0.0, -tamanho_box_corporal.y * 0.5)
	)
	body_collision.transform = body_transform
	if state == State.RUN_ATTACK:
		var runattack_box := run_attack_shape.shape as RectangleShape2D
		if runattack_box != null:
			runattack_box.size = interaction_size
		var run_attack_transform := animated_sprite.global_transform
		run_attack_transform.origin = animated_sprite.to_global(
			stable_anchor
			+ Vector2(
				ajuste_hitbox_corpo.x * facing_offset,
				-interaction_size.y * 0.5 + ajuste_hitbox_corpo.y
			)
		)
		run_attack_shape.global_transform = run_attack_transform


func _get_interaction_body_size() -> Vector2:
	if phase == CombatPhase.FASE_2:
		if state in [State.ATTACK, State.ATTACK2, State.RUN_ATTACK]:
			return tamanho_corpo_ataque_fase2
		return tamanho_corpo_idle_fase2
	if state in [State.ATTACK, State.ATTACK2, State.RUN_ATTACK]:
		return tamanho_corpo_ataque_fase1
	return tamanho_corpo_idle_fase1


func _get_frame_foot_anchor() -> Vector2:
	return _get_unshifted_frame_foot_anchor(animated_sprite.animation, animated_sprite.frame) + animated_sprite.offset


func _get_unshifted_frame_foot_anchor(animation_name: StringName, frame_index: int) -> Vector2:
	var frames := animated_sprite.sprite_frames
	if frames == null or not frames.has_animation(animation_name):
		return Vector2.ZERO
	var safe_frame := clampi(frame_index, 0, frames.get_frame_count(animation_name) - 1)
	var texture := frames.get_frame_texture(animation_name, safe_frame)
	if texture == null:
		return Vector2.ZERO
	var cache_key := texture.resource_path
	if cache_key.is_empty():
		cache_key = str(texture.get_instance_id())
	var pixel_anchor: Vector2
	if _frame_foot_anchor_cache.has(cache_key):
		pixel_anchor = _frame_foot_anchor_cache[cache_key]
	else:
		pixel_anchor = _calculate_frame_foot_anchor(texture)
		_frame_foot_anchor_cache[cache_key] = pixel_anchor

	if animated_sprite.centered:
		pixel_anchor -= texture.get_size() * 0.5
	if animated_sprite.flip_h:
		pixel_anchor.x = -pixel_anchor.x
	if animated_sprite.flip_v:
		pixel_anchor.y = -pixel_anchor.y
	return pixel_anchor


func _calculate_frame_foot_anchor(texture: Texture2D) -> Vector2:
	var image := texture.get_image()
	if image == null or image.is_empty():
		return Vector2.ZERO
	var width := image.get_width()
	var height := image.get_height()
	var first_y := int(floor(float(height) * 0.84))
	var weight_sum := 0.0
	var weighted_x_sum := 0.0
	var bottom_y := -1
	for y in range(first_y, height):
		for x in width:
			var alpha := image.get_pixel(x, y).a
			if alpha <= 0.05:
				continue
			weight_sum += alpha
			weighted_x_sum += float(x) * alpha
			bottom_y = maxi(bottom_y, y)
	if weight_sum <= 0.0:
		return Vector2.ZERO
	return Vector2(weighted_x_sum / weight_sum, float(bottom_y))


func _set_facing(look_left: bool) -> void:
	facing_left = look_left
	animated_sprite.flip_h = look_left
	_align_sprite_animation_anchor()
	_update_body_hitbox()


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
	damage_receiver_area.set_deferred("monitorable", enabled)


func _get_vertical_gap_to_player(player: Node2D) -> float:
	var player_shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if player_shape == null or player_shape.shape == null:
		return absf(player.global_position.y - contact_shape.global_position.y)
	var player_half_height := player_shape.shape.get_rect().size.y * absf(player_shape.global_scale.y) * 0.5
	var boss_half_height := _get_interaction_body_size().y * absf(contact_shape.global_scale.y) * 0.5
	var center_distance := absf(player_shape.global_position.y - contact_shape.global_position.y)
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
