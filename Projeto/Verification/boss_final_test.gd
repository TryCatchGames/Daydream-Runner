extends SceneTree
## Executar com: Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/boss_final_test.gd

const BOSS_SCENE := preload("res://Scenes/Personagens/inimigo_bossfinal.tscn")
const CAMERA_SHAKE_SCRIPT := preload("res://Scripts/camera_shake.gd")

class DummyPlayer:
	extends CharacterBody2D
	var health := 100

	func take_damage(amount: int, _attacker: Node2D = null) -> void:
		health = maxi(health - amount, 0)

var failures := 0
var checks := 0
var deaths := 0
var transition_impacts := 0
var last_shake_duration := 0.0
var shake_camera: Camera2D
var original_camera_offset := Vector2(3.0, -2.0)


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FALHA: ", message)


func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(0.0, 410.0)
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape2D.new()
	var floor_rectangle := RectangleShape2D.new()
	floor_rectangle.size = Vector2(2000.0, 20.0)
	floor_shape.shape = floor_rectangle
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var player := DummyPlayer.new()
	player.name = "DummyPlayer"
	player.position = Vector2(500.0, 207.5)
	player.collision_layer = 4
	player.collision_mask = 0
	var player_shape := CollisionShape2D.new()
	var player_rectangle := RectangleShape2D.new()
	player_rectangle.size = Vector2(24.0, 40.0)
	player_shape.shape = player_rectangle
	player.add_child(player_shape)
	world.add_child(player)
	shake_camera = Camera2D.new()
	shake_camera.offset = original_camera_offset
	shake_camera.set_script(CAMERA_SHAKE_SCRIPT)
	world.add_child(shake_camera)

	var boss := BOSS_SCENE.instantiate() as InimigoBossFinal
	boss.position = Vector2(0.0, 214.5)
	boss.velocidade_caminhada = 0.0
	boss.dano_contato = 0
	world.add_child(boss)
	boss.phase_transition_impact.connect(_on_transition_impact)
	_check(boss.health == 30 and boss.max_health == 30, "fase 1 inicia com 30 HP")
	_check(boss.fase_inicial == InimigoBossFinal.CombatPhase.FASE_1, "seletor do Inspector usa Fase 1 por padrao")
	_check(is_equal_approx(boss.explosion_sprite.position.y, -66.0), "explosao usa y -66 no primeiro quadro")
	_check(boss.vida_fase1 == 30 and boss.vida_fase2 == 40, "Inspector define 30 HP e 40 HP para as fases")
	_check(
		boss.attack_fase1_quadro_inicial == 9
		and boss.attack_fase1_quadro_final == 13
		and boss.attack2_fase1_quadro_inicial == 8
		and boss.attack2_fase1_quadro_final == 12
		and boss.attack_fase2_quadro_inicial == 7
		and boss.attack_fase2_quadro_final == 11
		and boss.attack2_fase2_quadro_inicial == 8
		and boss.attack2_fase2_quadro_final == 12,
		"janelas de ataque configuradas permanecem preservadas"
	)
	_check(
		is_equal_approx(boss.chance_attack_inicial, 2.0 / 3.0)
		and is_equal_approx(boss.chance_attack_apos_attack, 0.5),
		"probabilidades iniciais e apos attack usam os valores configurados"
	)
	_check(
		boss._choose_normal_attack(0.66) == &"attack"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.AFTER_ATTACK,
		"primeira escolha seleciona attack e guarda o historico"
	)
	_check(
		boss._choose_normal_attack(0.49) == &"attack"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.FORCE_ATTACK2,
		"apos attack, a decisao usa 50 por cento"
	)
	_check(
		boss._choose_normal_attack(0.99) == &"attack2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"dois attack consecutivos obrigam attack2 e resetam"
	)
	_check(boss._choose_normal_attack(0.0) == &"attack", "novo ciclo volta a probabilidade inicial")
	_check(
		boss._choose_normal_attack(0.99) == &"attack2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"attack2 reseta o ciclo mesmo apos um attack"
	)
	_check(
		boss._choose_normal_attack(0.99) == &"attack2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"attack2 inicial mantem o ciclo resetado"
	)
	_check(boss._choose_normal_attack(0.667) == &"attack2", "limite da probabilidade inicial preserva a chance de attack2")
	# Esta validacao testa janelas editadas pelo Inspector; os valores de producao foram conferidos acima.
	boss.attack_fase1_quadro_inicial = 6
	boss.attack_fase1_quadro_final = 11
	boss.attack2_fase1_quadro_inicial = 3
	boss.attack2_fase1_quadro_final = 7
	boss.attack_fase2_quadro_inicial = 6
	boss.attack_fase2_quadro_final = 11
	boss.attack2_fase2_quadro_inicial = 3
	boss.attack2_fase2_quadro_final = 7
	_check(boss.state == InimigoBossFinal.State.START and boss.animated_sprite.animation == &"start", "start toca uma vez no início")
	_check(boss.collision_layer == 0 and boss.collision_mask == 1 and boss.attack_area.collision_mask == 4, "start desativa o alvo de dano e mantém colisão com o cenário")
	_check(not boss.contact_area.monitoring and boss.contact_area.collision_mask == 4, "hitbox de contato usa a camada corporal do jogador e fica desligada no start")
	_check(not boss.body_collision.disabled and not boss.attack_area.monitoring and boss.attack_shape.disabled and boss.run_attack_shape.disabled, "corpo começa detectável e hitboxes ofensivas desligadas")
	var frames: SpriteFrames = boss.animated_sprite.sprite_frames
	for animation_name in [&"start", &"attack", &"attack2", &"morte", &"explosão", &"attack_fase2", &"attack2_fase2", &"morte_fase2", &"runattack_fase2"]:
		_check(not frames.get_animation_loop(animation_name), "%s termina sem repetir" % animation_name)
	boss.take_damage(1, player)
	_check(boss.health == 30, "start protege a vida até o combate começar")
	for frame in 110:
		await process_frame
		if boss.state != InimigoBossFinal.State.START:
			break
	_check(boss.state == InimigoBossFinal.State.IDLE and boss.animated_sprite.animation == &"idle", "start termina e libera a fase 1")
	_check(boss.collision_layer == 8 and boss.collision_mask == 1 and boss.contact_area.monitoring, "start reativa o alvo do boss para ataques do jogador")
	boss.set_physics_process(false)
	player.add_to_group("player")
	player.position = Vector2(150.0, 207.5)
	boss.collision_mask = 1
	boss.chance_attack_inicial = 1.0
	boss.chance_attack_apos_attack = 0.0
	boss.attack_cooldown = 0.0
	await physics_frame
	boss.set_physics_process(true)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.ATTACK and boss.animated_sprite.animation == &"attack", "ao entrar no alcance, a fase 1 inicia attack sem demora")
	_check(boss.ataques_normais_fase2 == 0, "ataques da fase 1 nao contam para a investida da fase 2")
	for frame in 160:
		await physics_frame
		if boss.state == InimigoBossFinal.State.ATTACK2:
			break
	_check(boss.state == InimigoBossFinal.State.ATTACK2 and boss.animated_sprite.animation == &"attack2", "com o jogador perto, a fase 1 segue pressionando com attack2")
	boss.set_physics_process(false)
	boss.collision_mask = 1
	player.health = 100
	player.position = Vector2(200.0, 207.5)

	var attack_animation_before_damage := boss.animated_sprite.animation
	var attack_frame_before_damage := boss.animated_sprite.frame
	boss.take_damage(1, player)
	_check(
		boss.health == 29
		and boss.state in [InimigoBossFinal.State.ATTACK, InimigoBossFinal.State.ATTACK2]
		and boss.animated_sprite.animation == attack_animation_before_damage
		and boss.animated_sprite.frame == attack_frame_before_damage,
		"dano durante ataque reduz HP sem interromper a animacao"
	)
	boss._finish_action()
	boss.take_damage(1, player)
	var phase1_animation_during_flash := boss.animated_sprite.animation
	var phase1_frame_during_flash := boss.animated_sprite.frame
	_check(
		boss.health == 28
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == phase1_animation_during_flash,
		"dano fora de ataque aplica flash sem trocar a animacao"
	)
	_check(is_equal_approx(boss.damage_flash_material.get_shader_parameter("flash_amount"), 1.0), "acerto inicia flash branco")
	boss.take_damage(1, player)
	_check(
		boss.health == 27
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == phase1_animation_during_flash
		and boss.animated_sprite.frame == phase1_frame_during_flash
		and is_equal_approx(boss.damage_flash_material.get_shader_parameter("flash_amount"), 1.0),
		"acertos consecutivos piscam sem reiniciar idle"
	)
	boss.take_damage(1, player)
	_check(boss.health == 26 and boss.state == InimigoBossFinal.State.IDLE, "boss continua recebendo dano durante o flash")
	boss.attack_cooldown = 0.0
	boss.chance_attack_inicial = 1.0
	boss.attack_sequence_state = InimigoBossFinal.AttackSequenceState.INITIAL
	player.position = Vector2(100.0, 207.5)
	boss._physics_process(1.0 / 60.0)
	_check(
		boss.state == InimigoBossFinal.State.ATTACK
		and boss.animated_sprite.animation == &"attack"
		and is_zero_approx(boss.attack_cooldown),
		"boss continua apto a atacar enquanto o flash toca"
	)
	boss.chance_attack_inicial = 2.0 / 3.0
	boss._finish_action()
	boss.attack_sequence_state = InimigoBossFinal.AttackSequenceState.INITIAL

	boss._begin_attack(&"attack")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 5
	boss._on_frame_changed()
	var health_before_damage_during_attack := boss.health
	boss.take_damage(1, player)
	_check(
		boss.health == health_before_damage_during_attack - 1
		and boss.state == InimigoBossFinal.State.ATTACK
		and boss.animated_sprite.animation == &"attack"
		and boss.animated_sprite.frame == 5,
		"dano durante attack reduz HP sem trocar para hurt nem reiniciar o ataque"
	)
	boss._finish_action()

	player.position = Vector2(50.0, 207.5)
	boss._set_facing(false)
	boss._begin_attack(&"attack")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 5
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring and boss.attack_shape.disabled, "attack fica desligado antes do quadro 6")
	boss.animated_sprite.frame = 6
	boss._on_frame_changed()
	await physics_frame
	await physics_frame
	_check(boss.attack_area.monitoring and not boss.attack_shape.disabled, "attack ativa no quadro 6")
	_check(player.health == 98, "attack causa 2 de dano uma vez mesmo com contato contínuo")
	boss.animated_sprite.frame = 11
	boss._on_frame_changed()
	await physics_frame
	_check(boss.attack_area.monitoring, "attack mantém a hitbox no quadro 11")
	boss.animated_sprite.frame = 12
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring and boss.attack_shape.disabled, "attack desliga após o quadro 11")
	boss._finish_action()
	player.health = 100

	boss._begin_attack(&"attack2")
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 2
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring, "attack2 fica desligado antes do quadro 3")
	boss.animated_sprite.frame = 3
	boss._on_frame_changed()
	await physics_frame
	await physics_frame
	_check(boss.attack_area.monitoring and player.health == 99, "attack2 ativa no quadro 3 e causa 1 de dano")
	boss.animated_sprite.frame = 7
	boss._on_frame_changed()
	await physics_frame
	_check(boss.attack_area.monitoring and player.health == 99, "attack2 mantém a hitbox sem repetir dano no quadro 7")
	boss.animated_sprite.frame = 8
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring, "attack2 desliga após o quadro 7")
	_check(boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL, "escolher attack2 reseta a sequencia na fase 1")
	boss._finish_action()
	boss.chance_attack_inicial = 2.0 / 3.0
	boss.chance_attack_apos_attack = 0.5

	player.health = 100
	boss.take_damage(boss.health, player)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.PHASE_TRANSITION and boss.health == 0, "0 HP inicia a transição sem recuperar a vida da fase 1")
	_check(boss.animated_sprite.animation == &"morte" and not boss.attack_area.monitoring, "transição toca morte e desliga ataques")
	_check(not boss.body_collision.disabled and boss.collision_layer == 0 and boss.collision_mask == 1, "na morte mantém o corpo no cenário sem ser atacável")
	_check(boss.attack_shape.disabled and boss.run_attack_shape.disabled, "na morte nenhuma hitbox ofensiva fica ativa")
	boss.take_damage(1, player)
	_check(boss.health == 0, "boss ignora dano durante a transição")
	var transition_start_y := boss.position.y
	boss.set_physics_process(true)
	for frame in 4:
		await physics_frame
	boss.set_physics_process(false)
	_check(boss.is_on_floor() and absf(boss.position.y - transition_start_y) < 1.0, "boss permanece apoiado no chão durante morte")
	_check(player.health == 100, "encostar no boss durante morte não causa dano ao jogador")
	var explosion_started_on_frame_35 := false
	for frame in 360:
		await process_frame
		if boss.explosion_sprite.visible:
			explosion_started_on_frame_35 = true
			break
	_check(explosion_started_on_frame_35, "sinal real da animação inicia a explosão durante a transição")
	_check(
		boss.animated_sprite.frame == 35
		and boss.explosion_sprite.animation == &"explosão"
		and boss.explosion_sprite.is_playing(),
		"explosão começa no quadro 35 da morte e sua animação está tocando"
	)
	_check(transition_impacts == 1, "frame 35 dispara tremor uma vez na transição normal")
	_check(last_shake_duration > 1.6 and last_shake_duration < 1.9, "tremor cobre o restante da animação morte")
	await process_frame
	_check(shake_camera.offset != original_camera_offset, "Camera2D treme junto com a explosão")
	_check(
		is_equal_approx(boss.explosion_sprite.modulate.a, boss.opacidade_explosao),
		"explosao preserva a opacidade configurada no Inspector"
	)
	_check(
		boss.explosion_sprite.z_index == boss.animated_sprite.z_index
		and boss.explosion_sprite.get_index() < boss.animated_sprite.get_index(),
		"explosao fica acima do cenario e atras do boss pela ordem dos nos"
	)
	_check(is_equal_approx(boss.explosion_sprite.position.y, -66.0), "explosao continua em y -66 durante a reproducao")
	var explosion_frame_when_started := boss.explosion_sprite.frame
	for frame in 10:
		await process_frame
	_check(
		boss.explosion_sprite.frame > explosion_frame_when_started,
		"animação da explosão avança sem interromper morte"
	)
	var position_during_transition := boss.position
	boss.animated_sprite.frame = 48
	boss._on_animation_finished()
	_check(boss.phase == InimigoBossFinal.CombatPhase.FASE_2 and boss.health == 40 and boss.max_health == 40, "segunda fase começa com 40 HP próprios")
	_check(
		boss.ataques_normais_fase2 == 0
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"transicao reinicia os contadores da fase 2"
	)
	_check(
		boss._choose_normal_attack(0.66) == &"attack_fase2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.AFTER_ATTACK,
		"fase 2 inicia o mesmo ciclo probabilistico com ataque da fase correta"
	)
	_check(
		boss._choose_normal_attack(0.49) == &"attack_fase2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.FORCE_ATTACK2,
		"fase 2 tambem aplica 50 por cento apos attack_fase2"
	)
	_check(
		boss._choose_normal_attack(0.99) == &"attack2_fase2"
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"dois ataques fortes da fase 2 obrigam attack2_fase2"
	)
	_check(boss.animated_sprite.animation == &"idle_fase2", "segunda fase começa com animação fase2")
	_check(boss.position == position_during_transition, "efeito visual não move o boss")
	_check(not boss.body_collision.disabled and (boss.body_collision.shape as RectangleShape2D).size == boss.tamanho_box_corporal, "Box corporal mantem suas dimensoes compactas na fase 2")
	_check(boss.animated_sprite.sprite_frames.get_frame_count(&"walk_fase2") == 10, "walk_fase2 usa os quadros Ember existentes")
	_check(is_equal_approx(boss.chance_attack_inicial, 2.0 / 3.0), "fase 2 preserva a probabilidade inicial de attack")
	boss._set_state_animation(InimigoBossFinal.State.WALK, &"walk")
	_check(boss.animated_sprite.animation == &"walk_fase2", "locomoção da fase 2 usa exclusivamente walk_fase2")
	boss._set_state_animation(InimigoBossFinal.State.IDLE, &"idle")

	boss.take_damage(1, player)
	_check(
		boss.health == 39
		and boss.state == InimigoBossFinal.State.IDLE
		and boss.animated_sprite.animation == &"idle_fase2"
		and is_equal_approx(boss.damage_flash_material.get_shader_parameter("flash_amount"), 1.0),
		"dano na fase 2 usa flash sem trocar idle_fase2"
	)
	boss.chance_attack_inicial = 1.0
	boss.attack_sequence_state = InimigoBossFinal.AttackSequenceState.INITIAL
	boss.attack_cooldown = 0.0
	player.position = Vector2(100.0, 207.5)
	boss._physics_process(1.0 / 60.0)
	_check(
		boss.state == InimigoBossFinal.State.ATTACK
		and boss.animated_sprite.animation == &"attack_fase2",
		"fase 2 continua atacando durante o flash"
	)
	boss.chance_attack_inicial = 2.0 / 3.0
	boss._finish_action()
	boss._begin_attack(&"attack_fase2")
	boss.animated_sprite.pause()
	player.health = 100
	boss.animated_sprite.frame = 5
	boss._on_frame_changed()
	await physics_frame
	_check(player.health == 100 and not boss.attack_area.monitoring, "attack_fase2 não atinge antes do quadro 6")
	boss.animated_sprite.frame = 6
	boss._on_frame_changed()
	await physics_frame
	await physics_frame
	_check(boss.attack_area.monitoring, "attack_fase2 usa a janela do quadro 6")
	_check(player.health == 98, "attack_fase2 causa 2 de dano apenas uma vez")
	boss.animated_sprite.frame = 12
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring, "attack_fase2 desliga após o quadro 11")
	boss._finish_action()
	boss._begin_attack(&"attack2_fase2")
	boss.animated_sprite.pause()
	player.health = 100
	boss.animated_sprite.frame = 2
	boss._on_frame_changed()
	await physics_frame
	_check(player.health == 100 and not boss.attack_area.monitoring, "attack2_fase2 não atinge antes do quadro 3")
	boss.animated_sprite.frame = 3
	boss._on_frame_changed()
	await physics_frame
	await physics_frame
	_check(boss.attack_area.monitoring and player.health == 99, "attack2_fase2 causa 1 de dano no quadro 3")
	boss.animated_sprite.frame = 8
	boss._on_frame_changed()
	await physics_frame
	_check(not boss.attack_area.monitoring and player.health == 99, "attack2_fase2 desliga após o quadro 7 sem repetir dano")
	boss._finish_action()

	# Testa a contagem de tres ataques normais antes da investida.
	boss.ataques_normais_fase2 = 0
	boss.attack_sequence_state = InimigoBossFinal.AttackSequenceState.INITIAL
	boss.attack_cooldown = 0.0
	boss.chance_attack_inicial = 1.0
	boss.chance_attack_apos_attack = 1.0
	boss.collision_mask = 1
	player.position = Vector2(150.0, 207.5)
	boss.position = Vector2(0.0, 214.5)
	boss.set_physics_process(true)
	await physics_frame
	_check(
		boss.state == InimigoBossFinal.State.ATTACK
		and boss.animated_sprite.animation == &"attack_fase2"
		and boss.ataques_normais_fase2 == 1,
		"primeiro ataque normal da fase 2 inicia a contagem"
	)
	boss._finish_action()
	boss.attack_cooldown = 0.0
	await physics_frame
	_check(
		boss.state == InimigoBossFinal.State.ATTACK
		and boss.ataques_normais_fase2 == 2,
		"segundo ataque normal nao antecipa a investida"
	)
	boss._finish_action()
	boss.attack_cooldown = 0.0
	await physics_frame
	_check(
		boss.state == InimigoBossFinal.State.ATTACK2
		and boss.animated_sprite.animation == &"attack2_fase2"
		and boss.ataques_normais_fase2 == 3,
		"terceiro ataque normal completa a contagem antes da investida"
	)
	boss._finish_action()
	boss.attack_cooldown = 0.0
	await physics_frame
	_check(
		boss.state == InimigoBossFinal.State.RUN_ATTACK
		and boss.animated_sprite.animation == &"runattack_fase2",
		"runattack substitui a escolha normal apos tres ataques"
	)
	_check(boss.ataques_normais_fase2 == 3, "contagem mantem os tres ataques ate a investida terminar")
	boss.set_physics_process(false)
	boss._finish_action()
	_check(
		boss.ataques_normais_fase2 == 0
		and boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL,
		"fim da investida reinicia contador e ciclo probabilistico"
	)

	# A investida pendente continua esperando o jogador entrar no alcance.
	boss.attack_cooldown = 0.0
	boss.ataques_normais_fase2 = 3
	player.position = Vector2(500.0, 207.5)
	boss.take_damage(1, player)
	boss.set_physics_process(true)
	for frame in 10:
		await physics_frame
	_check(
		boss.ataques_normais_fase2 == 3
		and boss.state in [InimigoBossFinal.State.IDLE, InimigoBossFinal.State.WALK]
		and not boss.attack_area._is_effectively_active(),
		"boss nao investe enquanto o jogador esta fora do alcance"
	)
	player.position = Vector2(150.0, 207.5)
	for frame in 100:
		await physics_frame
		if boss.state == InimigoBossFinal.State.RUN_ATTACK:
			break
	_check(boss.state == InimigoBossFinal.State.RUN_ATTACK, "runattack pendente inicia quando o jogador entra no alcance")
	boss.set_physics_process(false)
	boss._finish_action()
	player.position = Vector2(500.0, 207.5)
	await physics_frame
	boss.position = Vector2(0.0, 214.5)
	boss._set_facing(false)
	boss._begin_attack(&"runattack_fase2")
	boss.animated_sprite.pause()
	boss.set_physics_process(true)
	var runattack_start_frame := boss.runattack_quadro_inicial
	boss.animated_sprite.frame = runattack_start_frame - 1
	await physics_frame
	_check(is_zero_approx(boss.position.x), "runattack aguarda o quadro configurado para iniciar o movimento")
	boss.animated_sprite.frame = runattack_start_frame
	boss._on_frame_changed()
	await physics_frame
	_check(boss.position.x > 0.0 and boss.attack_area.monitoring, "runattack avança e ativa a hitbox no quadro configurado")
	_check(boss.run_attack_shape.disabled == false and boss.attack_shape.disabled, "investida usa apenas sua hitbox")
	_check(boss.facing_left == false, "investida vira para o jogador")
	boss.set_physics_process(false)
	boss._finish_action()

	player.health = 100
	player.position = Vector2(250.0, 207.5)
	boss.position = Vector2(0.0, 214.5)
	boss._set_facing(false)
	boss._begin_attack(&"runattack_fase2")
	boss.animated_sprite.pause()
	boss.set_physics_process(true)
	boss.animated_sprite.frame = boss.runattack_quadro_inicial
	boss._on_frame_changed()
	for frame in 100:
		await physics_frame
		if player.health < 100 or boss.state != InimigoBossFinal.State.RUN_ATTACK:
			break
	boss.set_physics_process(false)
	_check(player.health == 99 and boss.state == InimigoBossFinal.State.IDLE, "investida acerta uma vez, causa 1 de dano e encerra")

	boss.died.connect(_on_boss_died)
	boss.health = 1
	boss.take_damage(1, player)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.DEATH and boss.animated_sprite.animation == &"morte_fase2", "0 HP na fase 2 toca morte_fase2")
	_check(deaths == 1 and not boss.attack_area.monitoring, "morte final sinaliza uma vez e desliga ataques")
	boss._on_animation_finished()
	_check(boss.state == InimigoBossFinal.State.DEAD and boss.is_queued_for_deletion(), "fim de morte_fase2 encerra o boss")

	var phase2_start_boss := BOSS_SCENE.instantiate() as InimigoBossFinal
	phase2_start_boss.fase_inicial = InimigoBossFinal.CombatPhase.FASE_2
	phase2_start_boss.position = Vector2(-300.0, 214.5)
	phase2_start_boss.phase_transition_impact.connect(_on_transition_impact)
	world.add_child(phase2_start_boss)
	phase2_start_boss.set_physics_process(false)
	_check(
		phase2_start_boss.state == InimigoBossFinal.State.PHASE_TRANSITION
		and phase2_start_boss.phase == InimigoBossFinal.CombatPhase.FASE_2
		and phase2_start_boss.animated_sprite.animation == &"morte",
		"seletor Fase 2 inicia diretamente na transformacao, sem combate da fase 1"
	)
	_check(
		phase2_start_boss.health == 40
		and phase2_start_boss.max_health == 40
		and not phase2_start_boss.attack_area.monitoring
		and phase2_start_boss.collision_layer == 0,
		"transformacao inicial da fase 2 preserva vida propria e bloqueia combate"
	)
	phase2_start_boss.animated_sprite.frame = 34
	phase2_start_boss._on_frame_changed()
	_check(not phase2_start_boss.explosion_sprite.visible, "transformacao inicial aguarda o quadro 35 para a explosao")
	phase2_start_boss.animated_sprite.frame = 35
	phase2_start_boss._on_frame_changed()
	_check(
		phase2_start_boss.explosion_sprite.visible
		and is_equal_approx(phase2_start_boss.explosion_sprite.modulate.a, phase2_start_boss.opacidade_explosao)
		and phase2_start_boss.explosion_sprite.z_index == phase2_start_boss.animated_sprite.z_index
		and phase2_start_boss.explosion_sprite.get_index() < phase2_start_boss.animated_sprite.get_index(),
		"transformacao exibe a explosao no quadro 35, acima do cenario e atras do boss"
	)
	_check(transition_impacts == 2, "inicio direto na fase 2 tambem dispara tremor uma vez")
	phase2_start_boss.animated_sprite.frame = 48
	phase2_start_boss._on_animation_finished()
	_check(
		phase2_start_boss.state == InimigoBossFinal.State.IDLE
		and phase2_start_boss.phase == InimigoBossFinal.CombatPhase.FASE_2
		and phase2_start_boss.health == 40
		and phase2_start_boss.max_health == 40
		and phase2_start_boss.animated_sprite.animation == &"idle_fase2",
		"fim da transformacao inicial comeca o combate em idle_fase2 com 40 HP"
	)
	_check(
		phase2_start_boss.ataques_normais_fase2 == 0
		and phase2_start_boss.attack_sequence_state == InimigoBossFinal.AttackSequenceState.INITIAL
		and phase2_start_boss._choose_normal_attack(0.66) == &"attack_fase2",
		"fase 2 inicializa contagem zerada e ciclo de ataque na configuracao inicial"
	)

	print("BOSS_FINAL: %d verificações, %d falhas" % [checks, failures])
	for _frame in 120:
		await process_frame
	_check(shake_camera.offset == original_camera_offset, "Camera2D retorna exatamente ao offset original")
	world.queue_free()
	quit(1 if failures else 0)


func _on_boss_died() -> void:
	deaths += 1


func _on_transition_impact(shake_duration: float) -> void:
	transition_impacts += 1
	last_shake_duration = shake_duration
	shake_camera.call("shake", shake_duration)
