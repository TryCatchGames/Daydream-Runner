extends SceneTree
## Executar com --headless --fixed-fps 60 --script res://Verification/inimigos_voadores_test.gd.

const DIABO := preload("res://Scenes/Personagens/inimigo_diabo_voador.tscn")
const VOADOR := preload("res://Scenes/Personagens/inimigoVoador.tscn")
const PLAYER := preload("res://Scenes/Personagens/player.tscn")
const SHURIKEN := preload("res://Scenes/Outros/shuriken.tscn")
const LEVEL_4 := preload("res://Scenes/Fases/Level_4.tscn")
const FIREBALL_PATH := "res://Scenes/Outros/bola_de_fogo.tscn"

var arena: Node2D
var score: ScoreSystem
var fireballs := 0
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	arena = Node2D.new()
	root.add_child(arena)
	current_scene = arena
	score = ScoreSystem.new()
	var source := ScoreSource.new()
	source.id = &"enemy_defeated"
	source.points = 10
	score.sources.append(source)
	arena.add_child(score)
	arena.child_entered_tree.connect(func(node: Node) -> void:
		if node.scene_file_path == FIREBALL_PATH:
			fireballs += 1
	)
	await _test_corpses()
	await _test_sword()
	await _test_shuriken()
	await _test_invincibility(false)
	await _test_invincibility(true)
	await _test_race_transition()
	print("INIMIGOS_VOADORES: %d verificações, %d falhas" % [checks, failures])
	quit(int(failures > 0))


func _test_corpses() -> void:
	var ninja := PLAYER.instantiate() as CharacterBody2D
	arena.add_child(ninja)
	ninja.set_physics_process(false)
	for packed: PackedScene in [DIABO, VOADOR]:
		var diabo := packed == DIABO
		var label := "diabo voador" if diabo else "voador de contato"
		var enemy := packed.instantiate() as CharacterBody2D
		enemy.position = Vector2(400, 300)
		ninja.position = Vector2(320, 300)
		arena.add_child(enemy)
		enemy.set_physics_process(false)
		await _frames(2)
		_check(ninja.test_move(ninja.global_transform, Vector2(120, 0)), label + ": vivo bloqueia passagem")
		var previous_score := score.get_score()
		var death_position := enemy.global_position
		var sprite := enemy.get_node("AnimatedSprite2D") as AnimatedSprite2D
		var sprite_position := sprite.global_position
		var last_frame := [0]
		sprite.frame_changed.connect(func() -> void: last_frame[0] = maxi(last_frame[0], sprite.frame))
		enemy.set_physics_process(true)
		enemy.call("take_damage", 99, ninja)
		enemy.call("take_damage", 99, ninja)
		await _frames(2)
		_check(enemy.collision_layer == 0 and enemy.collision_mask == 0
			and enemy.get_node("CollisionShape2D").disabled, label + ": corpo sem colisão")
		_check(not ninja.test_move(ninja.global_transform, Vector2(120, 0)), label + ": passagem imediata")
		_check(score.get_score() == previous_score + 10, label + ": pontuação única")

		var start_x := ninja.position.x
		for direction in [1.0, -1.0]:
			for step in 12:
				await physics_frame
				ninja.move_and_collide(Vector2(10.0 * direction, 0))
			var expected_x: float = start_x + (120.0 if direction > 0.0 else 0.0)
			_check(is_equal_approx(ninja.position.x, expected_x), label + ": passagem nos dois sentidos")

		# Força sobreposição para verificar a recuperação de colisão do corpo morto.
		for x in [375.0, 410.0, 440.0, 385.0, 320.0]:
			ninja.position.x = x
			await _frames(2)
		var displacement := enemy.global_position - death_position
		if not displacement.is_zero_approx():
			print(label, ": deslocamento do corpo durante passagem = ", displacement)
		if diabo:
			_check(enemy.global_position.is_equal_approx(death_position)
				and sprite.global_position.is_equal_approx(sprite_position), label + ": fumaça fixa")
		else:
			_check(enemy.global_position.is_equal_approx(death_position)
				and sprite.global_position.x > sprite_position.x
				and is_equal_approx(sprite.global_position.y, sprite_position.y),
				label + ": recuo visual na direção do golpe, sem deslocar o corpo")
			_check(enemy.get_node("AudioStreamPlayer").playing, label + ": áudio de morte")

		ninja.position = Vector2(death_position.x - 20, 160)
		await _frames(1)
		await physics_frame
		ninja.velocity = Vector2(0, 185 * Engine.physics_ticks_per_second)
		ninja.move_and_slide()
		_check(not ninja.is_on_floor() and ninja.position.y >= 344.0, label + ": corpo não serve de plataforma")
		_check(sprite.is_playing(), label + ": animação ainda em execução")
		var final_frame := sprite.sprite_frames.get_frame_count(sprite.animation) - 1
		await _frames(75)
		_check(last_frame[0] == final_frame, label + ": último quadro exibido")
		_check(not is_instance_valid(enemy), label + ": remoção ao terminar a animação")
	ninja.queue_free()
	await _frames(2)


func _test_sword() -> void:
	var ninja = PLAYER.instantiate()
	ninja.position = Vector2(350, 300)
	arena.add_child(ninja)
	ninja.set_physics_process(false)
	ninja.animated_sprite.play("Idle")
	var devil = DIABO.instantiate()
	# O corpo alcança a espada sem sobrepor o corpo do ninja.
	devil.position = Vector2(439, 285)
	arena.add_child(devil)
	devil.jogador = ninja
	devil.take_damage(1, ninja)
	_check(devil.animated_sprite.animation == &"dano" and devil.collision_layer == 2,
		"dano não fatal preserva colisão")
	devil._iniciar_ataque()
	devil.reposicionando = true
	devil.tempo_reposicionamento = 1.5
	var previous_score := score.get_score()
	var previous_fireballs := fireballs
	ninja.attack()
	ninja.animated_sprite.frame = ninja.ATTACK_HIT_FRAME
	await _frames(4)
	_check(devil.morreu and devil.animated_sprite.animation == &"morte",
		"espada acerta por sobreposição da hitbox durante o ataque inimigo")
	_check(not devil.reposicionando and is_zero_approx(devil.tempo_reposicionamento)
		and not devil.is_physics_processing(), "morte cancela reposicionamento e perseguição")
	await _frames(45)
	_check(fireballs == previous_fireballs and score.get_score() == previous_score + 10,
		"morte antes do disparo cancela bola de fogo e pontua uma vez")
	ninja.queue_free()
	await _frames(20)
	_check(not is_instance_valid(devil), "morte pela espada termina normalmente")
	if is_instance_valid(devil):
		devil.queue_free()
		await _frames(2)


func _test_shuriken() -> void:
	var devil = DIABO.instantiate()
	devil.position = Vector2(470, 300)
	arena.add_child(devil)
	devil.set_physics_process(false)
	var previous_score := score.get_score()
	for expected_health in [1, 0]:
		var shuriken := SHURIKEN.instantiate() as Area2D
		shuriken.position = Vector2(350, 286)
		arena.add_child(shuriken)
		await _frames(14)
		_check(not is_instance_valid(shuriken) and devil.health == expected_health,
			"shuriken real acerta o corpo e deixa %d PV" % expected_health)
	_check(devil.morreu and score.get_score() == previous_score + 10,
		"shuriken fatal dispara a morte e pontua")
	await _frames(60)
	_check(not is_instance_valid(devil), "morte pela shuriken termina normalmente")
	if is_instance_valid(devil):
		devil.queue_free()
		await _frames(2)


func _test_invincibility(dash: bool) -> void:
	var ninja = PLAYER.instantiate()
	ninja.position = Vector2(320, 320)
	arena.add_child(ninja)
	ninja.animated_sprite.play("Idle")
	var powers := ninja.get_node("PowerUps") as PlayerPowerUps
	powers.activate_invincibility(3.0)
	if dash:
		ninja.start_dash()
	else:
		await process_frame
		Input.action_press(&"pular")
		await _frames(1)
		Input.action_release(&"pular")
	_check(ninja.dashing if dash else ninja.velocity.y < 0.0,
		"dash ativo" if dash else "pulo em subida")
	var devil = DIABO.instantiate()
	devil.position = ninja.position + Vector2(25, 0)
	arena.add_child(devil)
	var death_positions: Array[Vector2] = []
	var record_death := func(_id: StringName, _amount: int, _total: int) -> void:
		death_positions.append(devil.global_position)
	score.points_awarded.connect(record_death)
	await _frames(5)
	score.points_awarded.disconnect(record_death)
	var movement := "dash" if dash else "pulo"
	_check(devil.morreu and ninja.health == ninja.MAX_HEALTH,
		"invencibilidade mata por contato sobreposto durante " + movement)
	_check(death_positions.size() == 1, movement + ": contato pontua uma vez")
	if death_positions.size() == 1:
		var death_position := death_positions[0]
		await _frames(10)
		_check(devil.position.is_equal_approx(death_position), movement + ": fumaça fica na posição fatal")
		_check(ninja.position.x > death_position.x + 55.0 if dash else ninja.position.y < death_position.y - 85.0,
			movement + ": jogador atravessa corpo morto com move_and_slide")
	ninja.queue_free()
	await _frames(65)
	_check(not is_instance_valid(devil), movement + ": animação termina e corpo sai da árvore")
	if is_instance_valid(devil):
		devil.queue_free()
		await _frames(2)


func _test_race_transition() -> void:
	var phase = LEVEL_4.instantiate()
	phase.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(phase)
	phase._ao_chegar_na_esquina(null, false)
	phase.trecho = phase.trecho.duplicate()
	phase.trecho.inimigos.assign([DIABO])
	phase.trecho.limite = 1
	var tick := 1.0 / Engine.physics_ticks_per_second
	phase._physics_process(tick)
	_check(phase.inimigos.get_child_count() == 1 and phase.ate_inimigo == phase.trecho.reposicao,
		"spawn de batalha respeita o intervalo configurado")
	var first = phase.inimigos.get_child(0)
	first.process_mode = Node.PROCESS_MODE_ALWAYS
	first.take_damage(99)
	phase.ate_inimigo = 0.0
	phase._physics_process(tick)
	_check(phase.inimigos.get_child_count() == 1, "o limite vale durante a animação de morte")
	await _frames(60)
	_check(phase.inimigos.get_child_count() == 0, "fim da animação libera vaga")
	phase.ate_inimigo = 2.0 * tick
	phase._physics_process(tick)
	_check(phase.inimigos.get_child_count() == 0, "vaga aguarda terminar o intervalo")
	phase._physics_process(tick)
	_check(phase.inimigos.get_child_count() == 1, "inimigo é reposto após o intervalo")
	if phase.inimigos.get_child_count() != 1:
		phase.free()
		return

	var devil = phase.inimigos.get_child(0)
	phase._iniciar_corrida()
	devil.process_mode = Node.PROCESS_MODE_ALWAYS
	devil.position = Vector2(-128, 350)
	devil.take_damage(99)
	var death_position: Vector2 = devil.position
	phase._physics_process(tick)
	_check(devil.position.x < -130.0 and devil.position.y == death_position.y,
		"na transição o cenário ainda arrasta o efeito de morte")
	_check(not devil.is_queued_for_deletion(), "saída da janela preserva animação de morte")
	await _frames(60)
	_check(not is_instance_valid(devil), "na corrida o efeito ainda se remove ao terminar")
	phase.free()


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
		await process_frame


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHA: ", message)
