extends SceneTree
## Executar com: Godot --headless --fixed-fps 60 --path Projeto --script res://Verification/boss_final_test.gd

const BOSS_SCENE := preload("res://Scenes/Personagens/inimigo_bossfinal.tscn")

class DummyPlayer:
	extends CharacterBody2D
	var health := 100

	func take_damage(amount: int, _attacker: Node2D = null) -> void:
		health = maxi(health - amount, 0)

var failures := 0
var checks := 0
var deaths := 0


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

	var boss := BOSS_SCENE.instantiate() as InimigoBossFinal
	boss.position = Vector2(0.0, 214.5)
	boss.velocidade_caminhada = 0.0
	boss.dano_contato = 0
	world.add_child(boss)
	_check(boss.health == 30 and boss.max_health == 30, "fase 1 inicia com 30 HP")
	_check(boss.vida_fase1 == 30 and boss.vida_fase2 == 40, "Inspector define 30 HP e 40 HP para as fases")
	_check(boss.state == InimigoBossFinal.State.START and boss.animated_sprite.animation == &"start", "start toca uma vez no início")
	_check(boss.collision_layer == 0 and boss.collision_mask == 1 and boss.attack_area.collision_mask == 4, "start colide com o cenário e ignora contato com o jogador")
	_check(not boss.contact_area.monitoring and boss.contact_area.collision_mask == 4, "hitbox de contato usa a camada corporal do jogador e fica desligada no start")
	_check(not boss.body_collision.disabled and not boss.attack_area.monitoring and boss.attack_shape.disabled and boss.run_attack_shape.disabled, "corpo começa detectável e hitboxes ofensivas desligadas")
	var frames: SpriteFrames = boss.animated_sprite.sprite_frames
	for animation_name in [&"start", &"attack", &"attack2", &"hurt", &"morte", &"explosão", &"attack_fase2", &"attack2_fase2", &"hurt_fase2", &"morte_fase2", &"runattack_fase2"]:
		_check(not frames.get_animation_loop(animation_name), "%s termina sem repetir" % animation_name)
	boss.take_damage(1, player)
	_check(boss.health == 30, "start protege a vida até o combate começar")
	for frame in 110:
		await process_frame
		if boss.state != InimigoBossFinal.State.START:
			break
	_check(boss.state == InimigoBossFinal.State.IDLE and boss.animated_sprite.animation == &"idle", "start termina e libera a fase 1")
	_check(boss.collision_layer == 8 and boss.collision_mask == 1 and boss.contact_area.monitoring, "start reativa detecção sem colisão física com o jogador")
	boss.set_physics_process(false)
	player.add_to_group("player")
	player.position = Vector2(150.0, 207.5)
	boss.collision_mask = 1
	boss.peso_attack_fase1 = 1.0
	boss.peso_attack2_fase1 = 0.0
	boss.attack_cooldown = 0.0
	await physics_frame
	boss.set_physics_process(true)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.ATTACK and boss.animated_sprite.animation == &"attack", "ao entrar no alcance, a fase 1 inicia attack sem demora")
	boss.peso_attack_fase1 = 0.0
	boss.peso_attack2_fase1 = 1.0
	for frame in 160:
		await physics_frame
		if boss.state == InimigoBossFinal.State.ATTACK2:
			break
	_check(boss.state == InimigoBossFinal.State.ATTACK2 and boss.animated_sprite.animation == &"attack2", "com o jogador perto, a fase 1 segue pressionando com attack2")
	boss.set_physics_process(false)
	boss.collision_mask = 1
	player.health = 100
	player.position = Vector2(200.0, 207.5)

	boss.take_damage(1, player)
	_check(boss.health == 29 and boss.state == InimigoBossFinal.State.HURT, "dano reduz HP e interrompe para hurt")
	_check(boss.animated_sprite.animation == &"hurt", "hurt corresponde à fase 1")
	boss._on_animation_finished()
	_check(boss.state == InimigoBossFinal.State.IDLE, "hurt retorna ao combate")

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
	_check(boss.peso_attack2_fase1 > boss.peso_attack_fase1, "pesos favorecem attack2 na fase 1")
	boss._finish_action()

	player.health = 100
	boss.take_damage(boss.health, player)
	_check(boss.state == InimigoBossFinal.State.PHASE_TRANSITION and boss.health == 0, "0 HP inicia a transição sem recuperar a vida da fase 1")
	_check(boss.animated_sprite.animation == &"morte" and not boss.attack_area.monitoring, "transição toca morte e desliga ataques")
	_check(not boss.body_collision.disabled and boss.collision_layer == 0 and boss.collision_mask == 1, "na morte mantém o corpo no cenário, sem colisão com ataques ou jogador")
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
	boss.animated_sprite.pause()
	boss.animated_sprite.frame = 34
	boss._on_frame_changed()
	_check(not boss.explosion_sprite.visible, "explosão ainda não aparece no quadro 34")
	boss.animated_sprite.frame = 35
	boss._on_frame_changed()
	_check(boss.explosion_sprite.visible, "explosão começa exatamente no quadro 35 da morte")
	_check(is_equal_approx(boss.explosion_sprite.modulate.a, 0.25), "explosão tem 25% de opacidade")
	_check(boss.explosion_sprite.z_index < boss.animated_sprite.z_index, "explosão renderiza atrás do boss")
	var position_during_transition := boss.position
	boss.animated_sprite.frame = 48
	boss._on_animation_finished()
	_check(boss.phase == InimigoBossFinal.CombatPhase.FASE_2 and boss.health == 40 and boss.max_health == 40, "segunda fase começa com 40 HP próprios")
	_check(is_equal_approx(boss.intervalo_runattack, 15.0) and is_equal_approx(boss.runattack_timer, 15.0), "temporizador da investida inicia com 15 segundos")
	_check(boss.animated_sprite.animation == &"idle_fase2", "segunda fase começa com animação fase2")
	_check(boss.position == position_during_transition, "efeito visual não move o boss")
	_check(not boss.body_collision.disabled and (boss.body_collision.shape as RectangleShape2D).size == boss.tamanho_corpo_idle_fase2, "hitbox corporal muda ao tamanho da fase 2")
	_check(boss.animated_sprite.sprite_frames.get_frame_count(&"walk_fase2") == 10, "walk_fase2 usa os quadros Ember existentes")
	_check(boss.peso_attack2_fase2 > boss.peso_attack_fase2, "pesos favorecem attack2 na fase 2")
	boss._set_state_animation(InimigoBossFinal.State.WALK, &"walk")
	_check(boss.animated_sprite.animation == &"walk_fase2", "locomoção da fase 2 usa exclusivamente walk_fase2")
	boss._set_state_animation(InimigoBossFinal.State.IDLE, &"idle")

	boss.take_damage(1, player)
	_check(boss.health == 39 and boss.animated_sprite.animation == &"hurt_fase2", "hurt_fase2 reduz vida da fase 2")
	boss._on_animation_finished()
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

	# Usa um intervalo curto apenas nesta validacao, para cobrir o ciclo sem esperar 15 s reais.
	boss.intervalo_runattack = 2.5
	boss.runattack_timer = boss.intervalo_runattack
	boss.attack_cooldown = 0.0
	boss.collision_mask = 1
	boss.peso_attack_fase2 = 1.0
	boss.peso_attack2_fase2 = 0.0
	player.position = Vector2(150.0, 207.5)
	boss.position = Vector2(0.0, 214.5)
	await physics_frame
	boss.set_physics_process(true)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.ATTACK and boss.animated_sprite.animation == &"attack_fase2", "fase 2 continua com ataque normal enquanto aguarda a investida")
	boss.peso_attack_fase2 = 0.0
	boss.peso_attack2_fase2 = 1.0
	for frame in 135:
		await physics_frame
		if boss.state == InimigoBossFinal.State.ATTACK2:
			break
	_check(boss.state == InimigoBossFinal.State.ATTACK2 and boss.animated_sprite.animation == &"attack2_fase2", "fase 2 tambem segue com attack2_fase2 entre investidas")
	boss.runattack_timer = 0.1
	for frame in 10:
		await physics_frame
	_check(boss.state == InimigoBossFinal.State.ATTACK2 and boss.runattack_timer <= 0.0, "temporizador vence durante attack2 sem interromper a animacao")
	for frame in 160:
		await physics_frame
		if boss.state == InimigoBossFinal.State.RUN_ATTACK:
			break
	_check(boss.state == InimigoBossFinal.State.RUN_ATTACK and boss.animated_sprite.animation == &"runattack_fase2", "investida pendente comeca quando o boss fica livre para atacar")
	_check(is_equal_approx(boss.runattack_timer, boss.intervalo_runattack), "timer reinicia quando a investida comeca")
	boss._finish_action()
	player.position = Vector2(500.0, 207.5)
	boss.attack_cooldown = 10.0
	await physics_frame
	for frame in 5:
		await physics_frame
	_check(boss.state != InimigoBossFinal.State.RUN_ATTACK and boss.runattack_timer > 0.0, "segunda investida nao acontece antes do intervalo")
	player.position = Vector2(90.0, 207.5)
	await physics_frame
	for frame in 160:
		await physics_frame
		if boss.state == InimigoBossFinal.State.RUN_ATTACK:
			break
	_check(boss.state == InimigoBossFinal.State.RUN_ATTACK, "investida periodica se repete depois do intervalo")
	boss.set_physics_process(false)
	boss._finish_action()
	boss.intervalo_runattack = 0.1
	boss.runattack_timer = boss.intervalo_runattack
	boss.damage_protection_timer = 0.0
	boss.accepted_hits_before_protection = 0
	boss.take_damage(1, player)
	boss.set_physics_process(true)
	for frame in 10:
		await physics_frame
	_check(boss.state == InimigoBossFinal.State.HURT and boss.runattack_timer <= 0.0 and not boss.attack_area.monitoring, "investida pendente aguarda o fim de hurt_fase2")
	for frame in 100:
		await physics_frame
		if boss.state == InimigoBossFinal.State.RUN_ATTACK:
			break
	_check(boss.state == InimigoBossFinal.State.RUN_ATTACK, "investida pendente inicia depois de hurt_fase2")
	boss.set_physics_process(false)
	boss._finish_action()
	boss.intervalo_runattack = 15.0
	boss.runattack_timer = 15.0
	boss.attack_cooldown = 10.0
	player.position = Vector2(500.0, 207.5)
	await physics_frame
	boss.set_physics_process(true)
	for frame in 897:
		await physics_frame
	_check(boss.state != InimigoBossFinal.State.RUN_ATTACK and boss.runattack_timer > 0.0, "temporizador padrao ainda nao inicia a investida antes de 15 segundos")
	for frame in 3:
		await physics_frame
	_check(boss.state != InimigoBossFinal.State.RUN_ATTACK and boss.runattack_timer <= 0.0, "investida fica pendente ao completar 15 segundos fora do alcance")
	player.position = Vector2(90.0, 207.5)
	await physics_frame
	_check(boss.state == InimigoBossFinal.State.RUN_ATTACK, "investida automatica inicia ao completar 15 segundos")
	boss.set_physics_process(false)
	boss._finish_action()

	player.position = Vector2(500.0, 207.5)
	await physics_frame
	boss.position = Vector2(0.0, 214.5)
	boss._set_facing(false)
	boss._begin_attack(&"runattack_fase2")
	boss.animated_sprite.pause()
	boss.set_physics_process(true)
	boss.animated_sprite.frame = 8
	await physics_frame
	_check(is_zero_approx(boss.position.x), "runattack não desloca o boss até o quadro 8")
	boss.animated_sprite.frame = 9
	boss._on_frame_changed()
	await physics_frame
	_check(boss.position.x > 0.0 and boss.attack_area.monitoring, "runattack começa a avançar e ativa a hitbox no quadro 9")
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
	boss.animated_sprite.frame = 9
	boss._on_frame_changed()
	await physics_frame
	await physics_frame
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

	print("BOSS_FINAL: %d verificações, %d falhas" % [checks, failures])
	world.queue_free()
	quit(1 if failures else 0)


func _on_boss_died() -> void:
	deaths += 1
