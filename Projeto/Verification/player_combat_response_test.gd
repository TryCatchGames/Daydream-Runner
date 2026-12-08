extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/player_combat_response_test.gd.

const PLAYER_SCENES := [
	preload("res://Scenes/Personagens/player.tscn"),
	preload("res://Scenes/Personagens/player_kunai.tscn"),
]

class Alvo:
	extends StaticBody2D
	var acertos := 0

	func take_damage(amount: int, _attacker: Node2D) -> void:
		acertos += amount

var _arena: Node2D
var _jogador
var _alvo: Alvo
var _contexto := ""
var _verificacoes := 0
var _falhas := 0


func _initialize() -> void:
	_verificar.call_deferred()


func _verificar() -> void:
	for cena: PackedScene in PLAYER_SCENES:
		_contexto = cena.resource_path.get_file()
		for quadro in [0, 3, 4]:
			await _montar(cena)
			await _verificar_cancelamento(quadro)
			await _desmontar()
		await _montar(cena)
		await _verificar_combo_e_recarga()
		await _verificar_cancelamento_no_ar()
		await _desmontar()
		if _contexto == "player.tscn":
			await _montar(cena)
			await _verificar_shuriken()
			await _desmontar()
		await _montar(cena)
		await _verificar_protecao()
		await _desmontar()
		await _montar(cena)
		await _verificar_power_up_e_morte()
		await _desmontar()
		await _montar(cena)
		await _verificar_controles_protegidos()
		await _desmontar()
		await _montar(cena)
		await _verificar_saida()
		await _desmontar()
	print("PLAYER_COMBAT_RESPONSE: %d verificações, %d falhas" % [_verificacoes, _falhas])
	quit(1 if _falhas else 0)


func _montar(cena: PackedScene) -> void:
	_arena = Node2D.new()
	root.add_child(_arena)
	var piso := StaticBody2D.new()
	piso.position = Vector2(600.0, 520.0)
	_colisao(piso, Vector2(3500.0, 40.0))
	_arena.add_child(piso)
	_alvo = Alvo.new()
	_alvo.position = Vector2(900.0, 472.0)
	_alvo.collision_layer = 2
	_alvo.add_to_group(&"inimigo")
	_colisao(_alvo, Vector2(10.0, 16.0))
	_arena.add_child(_alvo)
	_jogador = cena.instantiate()
	_jogador.position = Vector2(600.0, 470.0)
	_arena.add_child(_jogador)
	await _ate(func() -> bool:
		return _jogador.is_on_floor() and _jogador.animated_sprite.animation == &"Idle", 100)


func _desmontar() -> void:
	_arena.queue_free()
	await process_frame


func _verificar_cancelamento(quadro: int) -> void:
	_alvo.global_position = _jogador.sword_hitbox_shape.global_position
	await _quadros(2)
	await _tocar(&"attack")
	await _ate(func() -> bool: return _jogador.animated_sprite.frame >= quadro, 30)
	if quadro == 3:
		await _ate(func() -> bool: return _alvo.acertos == 1, 3)
	var acertos := _alvo.acertos
	_conferir(_jogador.animated_sprite.frame == quadro and acertos == int(quadro >= 3),
			"golpe real no quadro %d antes do dash" % quadro)

	await _tocar(&"dash")
	_conferir(_jogador.dashing and _jogador.animated_sprite.animation == &"Dash"
			and not _jogador.attacking and not _jogador.attack_held and not _jogador.combo_request,
			"dash encerra o ataque no quadro %d" % quadro)
	_jogador._on_sword_hitbox_body_entered(_alvo)
	_conferir(not _jogador.sword_hitbox.monitoring and _jogador.sword_hitbox_shape.disabled
			and _alvo.acertos == acertos, "hitbox fechada, acerto anterior preservado e callback descartado")
	await _ate(func() -> bool: return not _jogador.dashing, 50)
	await _quadros(2)
	_conferir(not _jogador.attacking and _alvo.acertos == acertos, "ataque cancelado não volta após o dash")
	await _tocar(&"attack")
	_conferir(_jogador.attacking and _jogador.animated_sprite.animation == &"Attack1Sword",
			"novo toque começa outro ataque enquanto o dash recarrega")


func _verificar_combo_e_recarga() -> void:
	await _tocar(&"attack")
	await _tocar(&"attack")
	_conferir(_jogador.combo_request, "segundo toque agenda o combo")
	_jogador.dash_cooldown_timer = 0.15
	await _tocar(&"dash")
	_conferir(not _jogador.dashing and _jogador.attacking and _jogador.combo_request,
			"dash em recarga preserva o ataque e o combo")
	await _ate(func() -> bool: return _jogador.animated_sprite.animation == &"Attack2Sword", 32)
	_conferir(_jogador.attacking and _jogador.animated_sprite.animation == &"Attack2Sword",
			"combo avança normalmente")
	await _tocar(&"dash")
	_conferir(_jogador.dashing and not _jogador.attacking, "dash cancela o segundo golpe")
	await _quadros(72)


func _verificar_cancelamento_no_ar() -> void:
	await _tocar(&"pular")
	await _tocar(&"attack")
	_conferir(not _jogador.is_on_floor() and _jogador.velocity.y < 0.0 and _jogador.attacking,
			"ataque inicia durante a subida")
	Input.action_press(&"attack")
	await _tocar(&"dash")
	Input.action_release(&"attack")
	_conferir(_jogador.dashing and _jogador.velocity.y == 0.0 and not _jogador.attacking
			and not _jogador.combo_request, "dash aéreo tem prioridade sobre o comando de combo")


func _verificar_shuriken() -> void:
	var save_manager := root.get_node("SaveManager")
	save_manager.set("shuriken_unlocked", true)
	_jogador.shuriken_enabled = true
	await _tocar(&"pular")
	await _tocar(&"shuriken")
	await _tocar(&"dash")
	_conferir(_jogador.shooting and not _jogador.dashing and not _jogador.is_on_floor(),
			"dash não interrompe a shuriken no ar")
	await _ate(func() -> bool: return not _jogador.shooting, 40)
	_conferir(_jogador.shuriken_spawned and _jogador.shuriken_recharge_remaining[0] > 0.0,
			"shuriken sai e consome uma carga")
	save_manager.set("shuriken_unlocked", false)


func _verificar_protecao() -> void:
	var sprite: AnimatedSprite2D = _jogador.animated_sprite
	var material := sprite.material as ShaderMaterial
	sprite.self_modulate.a = 0.8
	_jogador.health_changed.connect(func(_vida: int, _maximo: int) -> void: _jogador.take_damage(2),
			CONNECT_ONE_SHOT)
	_jogador.take_damage(1, _alvo)
	var knockback: Vector2 = _jogador.knockback_velocity
	var outra_fonte := Node2D.new()
	outra_fonte.position = _jogador.position - Vector2(200.0, 0.0)
	_arena.add_child(outra_fonte)
	_jogador.take_damage(1, outra_fonte)
	_conferir(_jogador.health == 5 and _jogador.took_damage and knockback.x < 0.0
			and _jogador.knockback_velocity == knockback and _jogador.audio_hurt.playing
			and material.get_shader_parameter(&"flash_amount") == 1.0
			and is_equal_approx(sprite.self_modulate.a, 0.8),
			"primeiro dano aplica áudio, flash e knockback uma vez, inclusive com callback reentrante")
	await _quadros(9)
	var translucido := sprite.self_modulate.a
	_conferir(translucido > 0.0 and translucido < 0.8
			and material.get_shader_parameter(&"flash_amount") == 0.0, "pisca após o flash, mantendo o sprite legível")
	_jogador.audio_hurt.stop()
	knockback = _jogador.knockback_velocity
	_jogador.take_damage(1, outra_fonte)
	_conferir(_jogador.health == 5 and _jogador.knockback_velocity == knockback
			and not _jogador.audio_hurt.playing and sprite.self_modulate.a == translucido
			and material.get_shader_parameter(&"flash_amount") == 0.0,
			"golpe bloqueado preserva o knockback e não reinicia áudio, flash ou piscar")
	paused = true
	await _quadros(55)
	_jogador.take_damage()
	_conferir(_jogador.health == 5 and sprite.self_modulate.a == translucido, "pausa congela proteção e piscar")
	paused = false
	await _quadros(20)
	await _tocar(&"dash")
	_conferir(_jogador.dashing and _jogador._damage_feedback.is_protected(), "dash disponível durante a proteção")
	await _quadros(17)
	_jogador.take_damage()
	_conferir(_jogador.health == 5 and _jogador._damage_feedback.is_protected(), "proteção segue ativa antes de 0,8 s")
	await _quadros(3)
	_jogador.take_damage()
	_conferir(not _jogador._damage_feedback.is_protected() and _jogador.dashing and _jogador.health == 5
			and is_equal_approx(sprite.self_modulate.a, 0.8), "após 0,8 s restaura opacidade e o dash ainda protege")
	await _ate(func() -> bool: return not _jogador.dashing, 50)
	_jogador.take_damage()
	_conferir(_jogador.health == 4 and _jogador._damage_feedback.is_protected(), "novo dano abre outra janela")


func _verificar_power_up_e_morte() -> void:
	var efeitos := _jogador.get_node("PowerUps") as PlayerPowerUps
	var sprite: AnimatedSprite2D = _jogador.animated_sprite
	var material := sprite.material as ShaderMaterial
	efeitos.activate_invincibility(0.1)
	_jogador.take_damage()
	_conferir(_jogador.health == 6 and not _jogador._damage_feedback.is_protected()
			and not _jogador.took_damage, "power-up evita dano sem iniciar proteção por dano")
	await _quadros(8)
	_jogador.take_damage()
	efeitos.activate_invincibility(0.2)
	await _quadros(9)
	_conferir(efeitos.is_invincible() and sprite.self_modulate.a < 1.0
			and efeitos.self_modulate.a == 1.0 and material.get_shader_parameter(&"flash_amount") == 0.0,
			"piscar do sprite coexiste com aura e flash em canais independentes")
	await _quadros(5)
	_jogador.take_damage()
	_conferir(not efeitos.is_invincible() and _jogador.health == 5 and _jogador._damage_feedback.is_protected(),
			"fim do power-up mantém a proteção pós-dano")
	efeitos.activate_invincibility(0.9)
	await _quadros(36)
	_jogador.take_damage(_jogador.health)
	_conferir(not _jogador._damage_feedback.is_protected() and efeitos.is_invincible() and _jogador.health == 5,
			"fim da proteção pós-dano mantém o power-up")
	await _quadros(21)
	_jogador.take_damage(_jogador.health)
	_conferir(_jogador.health == 0 and _jogador.is_queued_for_deletion()
			and not _jogador._damage_feedback.is_protected(), "golpe fatal encerra a proteção imediatamente")


func _verificar_saida() -> void:
	var sprite: AnimatedSprite2D = _jogador.animated_sprite
	_jogador.take_damage()
	await _quadros(9)
	if _jogador.has_method("start_exit_run"):
		_jogador.start_exit_run()
		_conferir(not _jogador._damage_feedback.is_protected() and sprite.self_modulate.a == 1.0,
				"saída de fase limpa proteção e opacidade")
	else:
		_jogador.die()
		_conferir(_jogador.health == 0 and not _jogador._damage_feedback.is_protected(),
				"derrota direta ignora a proteção")


func _verificar_controles_protegidos() -> void:
	_jogador.take_damage()
	var origem: Vector2 = _jogador.position
	Input.action_press(&"mover_tras")
	await _tocar(&"pular")
	Input.action_release(&"mover_tras")
	_conferir(_jogador.position.x > origem.x and _jogador.velocity.y < 0.0,
			"proteção após dano permite andar e pular")
	await _tocar(&"attack")
	_conferir(_jogador.attacking, "proteção após dano permite atacar")
	await _tocar(&"mover_baixo")
	_conferir(_jogador.velocity.y >= _jogador.fast_fall_initial_speed
			and _jogador._damage_feedback.is_protected(), "Fast Fall interrompe a subida durante a proteção")


func _colisao(corpo: PhysicsBody2D, tamanho: Vector2) -> void:
	var colisao := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = tamanho
	colisao.shape = retangulo
	corpo.add_child(colisao)


func _tocar(acao: StringName) -> void:
	Input.action_press(acao)
	await process_frame
	Input.action_release(acao)
	await process_frame


func _ate(condicao: Callable, limite: int) -> void:
	for _quadro in limite:
		if condicao.call():
			return
		await process_frame


func _quadros(total: int) -> void:
	for _quadro in total:
		await process_frame


func _conferir(condicao: bool, descricao: String) -> void:
	_verificacoes += 1
	if not condicao:
		_falhas += 1
		printerr("FALHA: ", _contexto, " | ", descricao)
