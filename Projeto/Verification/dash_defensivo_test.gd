extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/dash_defensivo_test.gd.

const KATANA := preload("res://Scenes/Personagens/player.tscn")
const KUNAI := preload("res://Scenes/Personagens/player_kunai.tscn")
const TERRESTRE := preload("res://Scenes/Personagens/inimigo_Esqueleto.tscn")
const VOADOR := preload("res://Scenes/Personagens/inimigoVoador.tscn")
const CHEFE := preload("res://Scenes/Personagens/boss1.tscn")
const CARRO := preload("res://Scenes/Carros/carro_azul.tscn")
const FOGO := preload("res://Scenes/Outros/bola_de_fogo.tscn")
const WATCHDOG := preload("res://Scenes/Outros/LeftScreenExitWatchdog.tscn")
const COLETAS := [
	preload("res://Scenes/PowerUps/ExtraHeart.tscn"),
	preload("res://Scenes/PowerUps/DoublePoints.tscn"),
	preload("res://Scenes/PowerUps/ExtraTime.tscn"),
	preload("res://Scenes/PowerUps/Invincibility.tscn"),
]

class Arena extends Node2D:
	var tempo_extra := 0.0

	func can_collect_extra_time() -> bool:
		return true

	func add_battle_time(segundos: float) -> void:
		tempo_extra += segundos

var _arena: Arena
var _jogador: CharacterBody2D
var _checks := 0
var _falhas := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	for cena: PackedScene in [KUNAI, KATANA]:
		for inimigo: PackedScene in [TERRESTRE, VOADOR, CHEFE]:
			await _testar_travessia(cena, inimigo)
		await _testar_ataques_e_coletas(cena)
		await _testar_sobreposicao(cena)
		await _testar_cenario(cena)
		await _testar_plataformas(cena)
		await _testar_interrupcao(cena)
		await _testar_prazo(cena, false)
		await _testar_prazo(cena, true)
	print("DASH DEFENSIVO: %d verificações, %d falhas" % [_checks, _falhas])
	quit(1 if _falhas else 0)


func _montar(cena: PackedScene, camada := 1, mascara := 3) -> void:
	_arena = Arena.new()
	root.add_child(_arena)
	current_scene = _arena
	_jogador = cena.instantiate()
	_jogador.collision_layer = camada
	_jogador.collision_mask = mascara
	_jogador.position = Vector2(240, 300)
	_arena.add_child(_jogador)
	_jogador.animated_sprite.play(&"Idle")


func _desmontar() -> void:
	_arena.queue_free()
	await _quadros(2)


func _testar_travessia(cena: PackedScene, inimigo_cena: PackedScene) -> void:
	_montar(cena, 5 if inimigo_cena == CHEFE else 1, 11 if inimigo_cena == CHEFE else 3)
	var score := ScoreSystem.new()
	var fonte := ScoreSource.new()
	fonte.id = &"enemy_defeated"
	fonte.points = 10
	score.sources.append(fonte)
	_arena.add_child(score)
	var inimigo: CharacterBody2D = inimigo_cena.instantiate()
	_arena.add_child(inimigo)
	inimigo.set_physics_process(false)
	var posicao: Vector2 = _jogador.collision.global_position + Vector2(92, 0)
	var forma := inimigo.get_node("CollisionShape2D") as CollisionShape2D
	inimigo.global_position += posicao - forma.global_position
	_jogador.set_physics_process(false)
	await _quadros(2)
	var vida_inimigo: int = inimigo.health
	var vida: int = _jogador.health
	var proba := Vector2(140, 0)
	var mascara := _jogador.collision_mask
	_check(_jogador.test_move(_jogador.global_transform, proba)
			and inimigo.test_move(inimigo.global_transform, -proba),
			"os corpos se bloqueiam antes do dash: " + inimigo_cena.resource_path)
	_jogador.start_dash()
	_check(not _jogador.test_move(_jogador.global_transform, proba)
			and not inimigo.test_move(inimigo.global_transform, -proba)
			and inimigo.get_collision_exceptions().has(_jogador), "travessia bilateral imediata")
	_jogador.set_physics_process(true)
	await _quadros(13)
	_check(_jogador.collision.global_position.x > posicao.x + 12.0,
			"movimento real cruza " + inimigo_cena.resource_path)
	_check(_jogador.health == vida and inimigo.health == vida_inimigo
			and _jogador.knockback_velocity == Vector2.ZERO and score.get_score() == 0,
			"dash sem dano nos dois lados e sem pontos")
	await _quadros(30)
	_check(not _jogador.dashing and _jogador.collision_mask == mascara
			and _jogador.get_collision_exceptions().is_empty(), "fim natural restaura colisão")
	await _desmontar()


func _testar_ataques_e_coletas(cena: PackedScene) -> void:
	_montar(cena)
	# Shift no controlador Kunai e RB no Katana, pelo mapeamento real.
	var evento: InputEvent
	if cena == KUNAI:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_SHIFT
		evento = tecla
	else:
		var botao := InputEventJoypadButton.new()
		botao.device = 3
		botao.button_index = JOY_BUTTON_RIGHT_SHOULDER
		evento = botao
	evento.pressed = true
	Input.parse_input_event(evento)
	Input.flush_buffered_events()
	await _quadros(2)
	evento.pressed = false
	Input.parse_input_event(evento)
	Input.flush_buffered_events()
	_check(_jogador.dashing, "entrada pelo InputMap: " + cena.resource_path)
	var inimigo: CharacterBody2D = TERRESTRE.instantiate()
	inimigo.position = Vector2(800, 300)
	_arena.add_child(inimigo)
	inimigo.set_physics_process(false)
	_check(inimigo.get_collision_exceptions().has(_jogador), "spawn durante o dash")
	var ataque: Area2D = inimigo.attack_area
	ataque.monitoring = true
	var hitbox: CollisionShape2D = inimigo.attack_shape
	hitbox.disabled = false
	inimigo._is_attacking = true
	inimigo._hitbox_active = true
	hitbox.global_position = _jogador.collision.global_position + Vector2(14, 0)
	var fogo: Area2D = FOGO.instantiate()
	fogo.position = _jogador.collision.global_position + Vector2(14, 0)
	fogo.speed = 0.0
	_arena.add_child(fogo)
	await _quadros(3)
	_check(not is_instance_valid(fogo) and inimigo._hit_targets.has(_jogador.get_instance_id()),
			"contato físico com projétil e melee")
	var poderes := _jogador.get_node("PowerUps") as PlayerPowerUps
	_check(_jogador.health == 6 and _jogador.knockback_velocity == Vector2.ZERO
			and not _jogador.audio_hurt.playing and not poderes.is_invincible()
			and not _jogador.took_damage,
			"ataques bloqueados preservam vida, Perfect Run e estado dos efeitos")
	for coleta: PackedScene in COLETAS:
		var item = coleta.instantiate()
		item.float_amplitude = 0.0
		item.position = _jogador.collision.global_position + Vector2(24, 0)
		_arena.add_child(item)
	await _quadros(4)
	_check(_jogador.dashing and _jogador.health == 8 and poderes.is_invincible()
			and poderes.double_points_remaining > 0.0 and _arena.tempo_extra == 10.0,
			"os quatro power-ups são coletados durante o dash")
	var corpo_inimigo := inimigo.get_node("CollisionShape2D") as CollisionShape2D
	inimigo.global_position += _jogador.collision.global_position - corpo_inimigo.global_position
	await _quadros(3)
	_check(_jogador.dashing and inimigo.health == 0, "Invencibilidade derrota inimigo durante o dash")
	await _quadros(30)
	_check(not _jogador.dashing and poderes.is_invincible(), "efeito permanece após o dash")
	await _desmontar()


func _testar_sobreposicao(cena: PackedScene) -> void:
	_montar(cena)
	var corpo := CharacterBody2D.new()
	corpo.collision_layer = 2
	corpo.add_to_group(&"inimigo")
	_retangulo(corpo, Vector2(380, 180))
	corpo.position = _jogador.collision.global_position + Vector2(275, 0)
	_arena.add_child(corpo)
	_jogador.start_dash()
	var quadros := 0
	while _jogador.dashing and quadros < 45:
		quadros += 1
		await process_frame
	_check(not _jogador.dashing and _jogador.get_collision_exceptions().has(corpo),
			"sobreposição no fim mantém só a exceção física")
	var posicao := _jogador.global_position
	_jogador.take_damage(1, corpo)
	_check(_jogador.health == 5 and _jogador.knockback_velocity.x != 0.0 and _jogador.took_damage,
			"vulnerabilidade imediata mesmo dentro do corpo")
	await _quadros(2)
	_check(_jogador.global_position.distance_to(posicao) < 45.0,
			"sem deslocamento brusco enquanto sobreposto")
	_jogador.global_position = corpo.global_position + Vector2(215, 0)
	await _quadros(2)
	_check(not corpo.get_collision_exceptions().has(_jogador)
			and not _jogador.get_collision_exceptions().has(corpo)
			and _jogador.test_move(_jogador.global_transform, Vector2(-80, 0)),
			"separação restaura colisão real nos dois sentidos")
	await _desmontar()


func _testar_cenario(cena: PackedScene) -> void:
	_montar(cena)
	var carro := CARRO.instantiate() as AnimatableBody2D
	carro.position = _jogador.collision.global_position + Vector2(246, -70)
	_arena.add_child(carro)
	_jogador.start_dash()
	await _quadros(15)
	_check(_jogador.get_slide_collision_count() > 0
			and _jogador.get_last_slide_collision().get_collider() == carro, "carro bloqueia o dash")
	await _desmontar()
	_montar(cena)
	var chao := StaticBody2D.new()
	var parede := StaticBody2D.new()
	_retangulo(chao, Vector2(3000, 20))
	_retangulo(parede, Vector2(20, 350))
	chao.position = _jogador.position + Vector2(0, 28)
	parede.position = _jogador.position + Vector2(130, 0)
	_arena.add_child(chao)
	_arena.add_child(parede)
	await _quadros(15)
	_check(_jogador.is_on_floor(), "chão antes do dash")
	_jogador.start_dash()
	await _quadros(16)
	_check(_jogador.is_on_floor() and _jogador.is_on_wall(), "piso e parede sólidos durante o dash")
	await _desmontar()


func _testar_prazo(cena: PackedScene, legado: bool) -> void:
	_montar(cena)
	_jogador.name = "Player"
	_jogador.position.x = -500.0
	var temporizador: Node
	if legado:
		temporizador = WATCHDOG.instantiate()
		temporizador.return_time_seconds = 0.08
	else:
		var moldura := TextureRect.new()
		var textura := GradientTexture2D.new()
		textura.width = 1280
		textura.height = 720
		moldura.texture = textura
		_arena.add_child(moldura)
		var indicador := preload("res://Scenes/Menus/offscreen_indicator.tscn").instantiate()
		moldura.add_child(indicador)
		temporizador = preload("res://Scripts/offscreen_survival.gd").new()
		temporizador.jogador = _jogador
		temporizador.indicador = indicador
		temporizador.detectar_sprite_no_viewport = true
		temporizador.tempo_maximo = 0.08
	_arena.add_child(temporizador)
	var poderes := _jogador.get_node("PowerUps") as PlayerPowerUps
	poderes.activate_invincibility(10.0)
	_jogador.start_dash()
	await _quadros(3)
	_check(is_instance_valid(_jogador) and _jogador.dashing, "fora da tela com dash antes do prazo")
	await _quadros(8)
	_check(not is_instance_valid(_jogador), "prazo fatal durante dash com Invencibilidade")
	await _desmontar()


func _testar_plataformas(cena: PackedScene) -> void:
	for inimigo in [true, false]:
		_montar(cena)
		var piso := StaticBody2D.new()
		piso.constant_linear_velocity.x = 330.0
		piso.position = _jogador.position + Vector2(0, 28)
		if inimigo:
			piso.collision_layer = 2
			piso.add_to_group(&"inimigo")
		else:
			piso.add_to_group(&"car_platform")
		_retangulo(piso, Vector2(1000, 20))
		_arena.add_child(piso)
		await _quadros(15)
		_check(_jogador.is_on_floor() and is_equal_approx(_jogador.get_platform_velocity().x, 330.0),
				"plataforma móvel reconhecida antes do dash")
		var inicio := _jogador.position.x
		_jogador.start_dash()
		await _quadros(1)
		var velocidade := 550.0 if inimigo else 880.0
		_check(is_equal_approx(_jogador.position.x - inicio, velocidade / 60.0),
				"transporte do primeiro quadro segue apenas a plataforma do cenário")
		await _desmontar()


func _testar_interrupcao(cena: PackedScene) -> void:
	_montar(cena)
	var inimigo: PhysicsBody2D = TERRESTRE.instantiate()
	inimigo.position = Vector2(800, 300)
	_arena.add_child(inimigo)
	inimigo.set_physics_process(false)
	inimigo.add_collision_exception_with(_jogador)
	_jogador.start_dash()
	_jogador.animated_sprite.play(&"Fall")
	_check(not _jogador.dashing and not _jogador.get_collision_exceptions().has(inimigo)
			and inimigo.get_collision_exceptions().has(_jogador),
			"interrupção restaura somente as exceções criadas pelo dash")
	inimigo.remove_collision_exception_with(_jogador)
	_jogador.dash_cooldown_timer = 0.0
	_jogador.start_dash()
	var jogador_antigo := _jogador
	_arena.remove_child(jogador_antigo)
	_check(not jogador_antigo.dashing and jogador_antigo.get_collision_exceptions().is_empty()
			and inimigo.get_collision_exceptions().is_empty(), "remoção durante dash limpa ambos os corpos")
	jogador_antigo.queue_free()
	await _desmontar()


func _retangulo(corpo: PhysicsBody2D, tamanho: Vector2) -> void:
	var forma := RectangleShape2D.new()
	forma.size = tamanho
	var colisor := CollisionShape2D.new()
	colisor.shape = forma
	corpo.add_child(colisor)


func _quadros(total: int) -> void:
	for quadro in total:
		await process_frame


func _check(condicao: bool, mensagem: String) -> void:
	_checks += 1
	if not condicao:
		_falhas += 1
		printerr("FALHA: ", mensagem)
