extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/perfect_run_test.gd.
## Use um APPDATA isolado com uma pasta chamada perfect_run_verification.

const PLAYERS := [
	preload("res://Scenes/Personagens/player.tscn"),
	preload("res://Scenes/Personagens/player_kunai.tscn"),
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/perfect_run_verification/"):
		printerr("Configure APPDATA em uma pasta isolada chamada perfect_run_verification.")
		quit(2)
		return
	for player_scene: PackedScene in PLAYERS:
		await _verify_damage(player_scene)
	_verify_scoring()
	await _verify_leaderboard()
	for phase in range(1, 6):
		await _verify_victory(phase, false)
		await _verify_victory(phase, true)
	await _verify_defeat_restart_and_abandon()
	await _verify_final_boss_attack()
	print("PERFECT RUN: %d verificações, %d falhas" % [_checks, _failures])
	quit(1 if _failures else 0)


func _verify_damage(scene: PackedScene) -> void:
	var player: CharacterBody2D = scene.instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var effects: PlayerPowerUps = player.get_node("PowerUps")
	var base: int = player.health
	var identity := scene.resource_path.get_file()
	player.take_damage(0)
	_check(not player.took_damage and player.health == base, "dano zero / " + identity)
	effects.activate_invincibility(10.0)
	player.take_damage(2)
	_check(not player.took_damage and player.health == base, "invencibilidade / " + identity)
	effects.restore_heart()
	_check(not player.took_damage and player.health == base + 2, "coleta de coração extra / " + identity)
	effects.clear_effects()
	_check(not player.took_damage and player.health == base, "limpeza de efeitos e capacidade / " + identity)
	effects.restore_heart()
	player.take_damage(1)
	_check(player.took_damage and player.health == base + 1, "perda de meio coração extra / " + identity)
	effects.restore_heart()
	_check(player.took_damage and player.health == base + 2, "cura completa preserva histórico / " + identity)
	player.queue_free()
	await process_frame


func _verify_scoring() -> void:
	var score := ScoreSystem.new()
	root.add_child(score)
	var source := ScoreSource.new()
	source.id = &"enemy_defeated"
	source.points = 25
	score.sources.append(source)
	var player: CharacterBody2D = PLAYERS[0].instantiate()
	root.add_child(player)
	player.get_node("PowerUps").activate_double_points(2.0)
	_check(score.award(source.id) == 50, "Double Points ativo")
	player.get_node("PowerUps").clear_effects()
	_check(score.award(source.id) == 25, "ganho fora do Double Points")
	var victory := score.finish_victory(player.took_damage)
	_check(victory.base_score == 75 and victory.final_score == 150 and victory.perfect_run, "Perfect Run dobra total acumulado")
	_check(score.finish_victory(true) == victory and score.finish() == 150 and score.award(source.id) == 0, "consolidação idempotente")
	score.reset()
	victory = score.finish_victory(false)
	_check(victory.perfect_run and victory.final_score == 0 and not victory.capped, "vitória com zero")
	score.reset()
	score.award(source.id, 60000)
	victory = score.finish_victory(false)
	_check(victory.base_score == 60000 and victory.capped and victory.final_score == 99999, "vitória limitada pelo teto")
	score.reset()
	score.award(source.id, 99999)
	victory = score.finish_victory(false)
	_check(victory.capped and victory.base_score == victory.final_score, "vitória já no teto")
	score.reset()
	score.max_score = 9223372036854775807
	score.award(source.id, 5000000000000000000)
	_check(score.finish_victory(false).final_score == score.max_score, "teto extremo sem overflow")
	score.reset()
	score.award(source.id, 100)
	_check(score.finish() == 100 and score.finish_victory(false) == null, "derrota não pode ser reconsolidada como vitória")
	player.free()
	score.free()


func _verify_leaderboard() -> void:
	var leaderboard := load("res://Scripts/leaderboard.gd") as Script
	var results := load("res://Scenes/Menus/leaderboard_results.tscn") as PackedScene
	var id := "level_4"
	for total: int in [9500, 8000, 6200, 5100, 4400]:
		var prior = leaderboard.Run.new(id, total)
		_check(prior.register("OLD") == OK, "recorde anterior disponível")
	var victory := ScoreSystem.Victory.new(4250, 99999, true)
	var run = leaderboard.Run.from_victory(id, victory)
	_check(run.position == 2 and run.score == 8500, "classificação usa o dobro")
	var display := results.instantiate()
	root.add_child(display)
	display.present(run, 4, "A volta para casa", true)
	var reveal: VBoxContainer = display.get_node("%ScoreReveal")
	var number: Label = reveal.get_node("ScoreLine/FinalScore")
	_check(number.text == "04250" and reveal.is_animating(), "placar parte do valor original")
	var initials: LineEdit = display.get_node("%Initials")
	for letter in "ZEN":
		var key := InputEventKey.new()
		key.keycode = letter.unicode_at(0) as Key
		key.unicode = key.keycode
		key.pressed = true
		root.push_input(key)
	await process_frame
	_check(initials.text == "ZEN", "digitação durante animação")
	await _click(display.get_node("%Save"))
	_check(run.saved and run.entries[1].score == 8500 and reveal.is_animating(), "mouse salva pontuação final durante contagem")
	var persisted: Dictionary = root.get_node("SaveManager").get_ranking(4)[1]
	_check(persisted.initials == "ZEN" and persisted.score == 8500, "pontuação registrada no Top 5")
	_check(run.register("DUP") == ERR_ALREADY_EXISTS, "sem duplicata")
	_check(await _until(func() -> bool: return not reveal.is_animating(), 110), "animação termina")
	_check(number.text == "08500" and reveal.get_node("ScoreLine/Multiplier").visible, "valor final e multiplicador persistem")
	display.queue_free()
	await process_frame
	display = results.instantiate()
	root.add_child(display)
	display.present(run, 4, "A volta para casa", true)
	reveal = display.get_node("%ScoreReveal")
	_check(not reveal.is_animating() and reveal.get_node("ScoreLine/FinalScore").text == "08500", "reabertura exibe resultado consolidado")
	var outside = leaderboard.Run.from_victory(id, ScoreSystem.Victory.new(100, 99999, true))
	display.present(outside, 4, "A volta para casa", true)
	_check(outside.position == 0 and reveal.is_animating() and not display.get_node("%Entry").visible, "celebra fora do Top 5")
	var left: Array[bool] = []
	display.continue_requested.connect(func() -> void: left.append(true))
	display.get_node("%Continue").grab_focus()
	await _joypad_confirm()
	_check(left.size() == 1 and outside.score == 200, "gamepad continua durante a celebração")
	display.present(outside, 4, "A volta para casa", true)
	_check(not reveal.is_animating() and reveal.get_node("ScoreLine/FinalScore").text == "00200",
			"reapresentar após pular mostra o total sem outra explosão")
	display.queue_free()
	await process_frame
	var record = leaderboard.Run.from_victory(id, ScoreSystem.Victory.new(61000, 99999, true))
	display = results.instantiate()
	root.add_child(display)
	display.present(record, 4, "A volta para casa", true)
	reveal = display.get_node("%ScoreReveal")
	_check(display.get_node("%Record").visible and "Teto atingido" in reveal.get_node("Ribbon/Hint").text,
			"novo recorde e indicação do teto coexistem")
	for _button_press in 3:
		await _tap_joypad(JOY_BUTTON_DPAD_UP)
		await _joypad_confirm()
	_check(record.saved and record.entries[0].initials == "AAA" and record.entries[0].score == 99999,
			"gamepad registra as iniciais e o valor no teto")
	_check(reveal.is_animating(), "atualização do ranking preserva a animação em curso")
	display.queue_free()
	await process_frame


func _verify_victory(phase: int, damaged: bool) -> void:
	var level := _load_phase(phase)
	var player = level.get_node("Player")
	var save_manager := root.get_node("SaveManager")
	var ranking_before: Array = save_manager.get_ranking(phase)
	if damaged:
		player.take_damage(1)
		player.get_node("PowerUps").restore_heart()
		_check(player.took_damage and player.health == 6, "cura na fase %d" % phase)
	var score: ScoreSystem = level.get_node("HUD/ScoreSystem")
	var base := 4250
	if phase == 3:
		var boss: Boss1 = level.get_node("Boss1")
		boss.set_physics_process(false)
		boss.take_damage(boss.health, player)
		base = level.points_for_victory + level.points_per_boss_hit
	elif phase == 5:
		var boss: InimigoBossFinal = level.get_node("ChefeFinal")
		player.set_physics_process(false)
		boss.set_physics_process(false)
		_check(await _until(func() -> bool: return boss.state != InimigoBossFinal.State.START, 180),
			"animação inicial do chefe final termina")
		boss.take_damage(boss.health, player)
		_check(await _until(func() -> bool: return boss.phase == InimigoBossFinal.CombatPhase.FASE_2, 420),
			"chefe final passa para a segunda forma")
		boss.take_damage(boss.health, player)
		base = 2 * level.points_per_boss_hit
	else:
		score.award(&"enemy_defeated", base)
		level.call("_concluir_fase" if phase == 1 else "_concluir")
		if phase == 4:
			player.left_screen_after_finish.emit()
	var expected := base if damaged else base * 2
	_check(save_manager.last_completed_stage == phase and save_manager.last_completed_score == expected,
		"conclusão da fase %d recebe o resultado consolidado" % phase)
	_check(save_manager.get_ranking(phase) == ranking_before, "fim da fase %d aguarda confirmação do nickname" % phase)
	var reveal: VBoxContainer
	if phase == 3:
		reveal = level.victory_score
		_check(level.end_overlay.visible and reveal.visible == not damaged and level.end_message.text.begins_with("SHURIKEN OBTIDA"), "tela própria da fase 3")
	else:
		var ready := await _until(func() -> bool: return level.has_node("Results"), 420)
		_check(ready, "fluxo de resultados abriu na fase %d" % phase)
		if ready:
			var display := level.get_node("Results")
			_check(display._run.score == expected, "ranking da fase %d usa resultado final" % phase)
			reveal = display.get_node("%ScoreReveal")
	if reveal != null:
		var badge: Label = reveal.get_node("ScoreLine/Multiplier")
		_check(badge.visible == not damaged and reveal.is_animating() == not damaged, "celebração na fase %d conforme dano recebido" % phase)
	_check(score.get_score() == expected, "pontuação consolidada na fase %d" % phase)
	level.queue_free()
	await process_frame


func _verify_defeat_restart_and_abandon() -> void:
	var level := _load_phase(2)
	var score: ScoreSystem = level.get_node("HUD/ScoreSystem")
	var player = level.get_node("Player")
	var saved: int = root.get_node("SaveManager").get_stage_score(2)
	score.award(&"enemy_defeated", 320)
	player.take_damage(player.health)
	_check(player.took_damage and score.get_score() == 320 and score.finish_victory(false) == null, "dano letal e derrota sem bônus")
	_check(root.get_node("SaveManager").get_stage_score(2) == saved, "derrota não persiste pontuação")
	level._reiniciar()
	await process_frame
	await process_frame
	level = current_scene
	player = level.get_node("Player")
	score = level.get_node("HUD/ScoreSystem")
	_check(not player.took_damage and score.get_score() == 0, "reinício limpa estado da partida")
	score.award(&"enemy_defeated", 555)
	change_scene_to_file("res://Scenes/Menus/menu_principal.tscn")
	await process_frame
	await process_frame
	_check(root.get_node("SaveManager").get_stage_score(2) == saved, "abandono não persiste pontuação")


func _verify_final_boss_attack() -> void:
	var level := _load_phase(5)
	var player = level.get_node("Player")
	var boss = level.get_node("ChefeFinal")
	player.position = Vector2(530, 615)
	boss.position = Vector2(734, 535)
	boss._set_facing(-1.0)
	_check(boss.health == 14 and level.boss_health.max_value == 14, "chefe final inicia com vida configurada")
	boss.set_physics_process(false)
	var collision := boss.get_node("CollisionShape2D") as CollisionShape2D
	var aim: Vector2 = player.ponto_disparo.global_position.direction_to(collision.global_position)
	player.executar_disparo(aim)
	_check(await _until(func() -> bool: return boss.health < 14, 45), "shuriken real atinge o chefe final")
	_check(level.score.get_score() == level.points_per_boss_hit, "acerto no chefe final concede pontos")
	boss.set_physics_process(true)
	_check(await _until(func() -> bool: return player.took_damage, 200), "disparo real do chefe final invalida Perfect Run")
	var saved: int = root.get_node("SaveManager").get_stage_score(5)
	player.take_damage(player.health)
	_check(level.defeat_screen.visible and not level.has_node("Results"), "derrota final abre tela de derrota")
	_check(root.get_node("SaveManager").get_stage_score(5) == saved, "derrota final mantém progresso anterior")
	level.queue_free()
	await process_frame


func _load_phase(phase: int) -> Node:
	var scene := load("res://Scenes/Fases/Level_%d.tscn" % phase) as PackedScene
	var level := scene.instantiate()
	root.add_child(level)
	current_scene = level
	level.set_physics_process(false)
	level.get_node("Player").set_physics_process(false)
	return level


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.global_position = point
	click.pressed = true
	root.push_input(click, true)
	await process_frame
	click.pressed = false
	root.push_input(click, true)
	await process_frame


func _joypad_confirm() -> void:
	await _tap_joypad(JOY_BUTTON_A)


func _tap_joypad(index: JoyButton) -> void:
	var button := InputEventJoypadButton.new()
	button.device = 3
	button.button_index = index
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	await process_frame
	button.pressed = false
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	await process_frame


func _until(condition: Callable, frames: int) -> bool:
	for index in frames:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FALHA: ", description)
