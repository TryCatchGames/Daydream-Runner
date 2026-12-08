extends SceneTree
## godot --headless --fixed-fps 60 --path Projeto --script res://Verification/dodge_combo_test.gd
## Para capturar o HUD no renderizador, execute sem --headless e acrescente -- --capture.

const HOLE := preload("res://Scenes/Outros/poste_caido.tscn")
const CAR := preload("res://Scenes/Carros/carro_azul.tscn")
const BUS := preload("res://Scenes/Carros/onibus_ufpel.tscn")
const DOUBLE_POINTS := preload("res://Scenes/PowerUps/DoublePoints.tscn")
const LEADERBOARD_PATH := "res://Scripts/leaderboard.gd"
const RESULTS_PATH := "res://Scenes/Menus/leaderboard_results.tscn"
const OBSTACLE := ScoreSystem.OBSTACLE_SOURCE
const ENEMY := ScoreSystem.ENEMY_SOURCE
const CAPTURES := "res://.godot/combo-captures"

var _checks := 0
var _failures := 0
var _capture_enabled := false
var _level: Node2D
var _player: CharacterBody2D
var _score: ScoreSystem
var _hud: Control
var _effects: PlayerPowerUps


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_capture_enabled = "--capture" in args and DisplayServer.get_name() != "headless"
	var crt := root.get_node("CRTEffect")
	crt.crt_enabled = false
	if _capture_enabled:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(960, 540) if "--small" in args else Vector2i(1280, 720)
		DirAccess.make_dir_recursive_absolute(CAPTURES)
	if "--ranking-write" in args or "--ranking-read" in args:
		_test_ranking("--ranking-write" in args)
	else:
		_test_configuration()
		await _test_level_one()
		await _test_level_two()
		await _test_level_four()
		await _test_boss_results()
		await _test_restart_and_menu()
	print("DODGE COMBO: %d verificações, %d falhas" % [_checks, _failures])
	quit(int(_failures > 0))


func _test_configuration() -> void:
	var custom := DodgeComboRules.new()
	custom.first_threshold = 2
	custom.second_threshold = 4
	custom.third_threshold = 6
	custom.first_multiplier = 1.25
	custom.second_multiplier = 1.75
	custom.third_multiplier = 2.4
	var score := _make_score(custom)
	for expected: int in [15, 19, 19, 26, 26, 36, 36]:
		_check(score.award(OBSTACLE, 15) == expected, "Limites e multiplicadores personalizados")
	score.free()
	custom.second_threshold = 1
	score = _make_score(custom)
	for expected: int in [15, 15, 15, 15, 23]:
		_check(score.award(OBSTACLE, 15) == expected, "Ordem inválida recua aos padrões")
	score.free()
	custom.enabled = false
	score = _make_score(custom)
	_check(score.award(OBSTACLE, 15) == 15 and score.get_current_combo() == 0, "Combo desativado")
	score.free()
	score = _make_score(DodgeComboRules.new())
	for count in 4:
		score.award(OBSTACLE, 15)
	score.max_score = 70
	_check(score.award(OBSTACLE, 15) == 10 and score.get_combo_multiplier() == 1.5, "Teto limita o ganho efetivo")
	_check(score.award(OBSTACLE, 15) == 0 and score.get_current_combo() == 5, "Esquiva sem recompensa no teto não avança o combo")
	score.max_score = 99999
	var victory := score.finish_victory(false)
	_check(victory.base_score == 70 and victory.final_score == 140 and victory.best_combo == 5, "Perfect Run dobra o total acumulado com combo")
	score.free()


func _test_level_one() -> void:
	await _start_level(1)
	_level._ao_concluir_tutorial_movimento()
	_level.get_node("CarSpawnManager").stop_spawning()
	_level._ate_obstaculo = 9999.0
	_level._ate_coleta = 9999.0
	_player.tutorial_vertical_locked = true
	_player.tem_esteira = true
	_level.esteira.set_scrolling_enabled(true)
	_player.position = Vector2(700, 285)
	var first := _place_hole(890.0, 598.0)
	var second := _place_hole(1120.0, 598.0)
	await _frames(2)
	first.position.x = 280.0
	second.position.x = 510.0
	await _frames(2)
	_check(_score.get_score() == 30 and _score.get_current_combo() == 2, "Duas ocorrências válidas no mesmo quadro contam individualmente no tutorial")
	_level._concluir_fase()
	await _frames(90)
	_level.get_node("Interface/RankingPopup")._dismiss()
	await _frames(2)
	var results := _level.get_node_or_null("Results")
	_check(results != null and results.get_node("%BestComboValue").text == "2 ESQUIVAS", "Aviso do tutorial precede resultados com maior combo")
	await _unload_level()


func _test_level_two() -> void:
	await _start_level(2)
	_player.can_move = false
	_check(_score.get_current_combo() == 0 and _score.get_combo_multiplier() == 1.0 and not _hud.visible, "Início zerado e oculto")
	await _capture("00-sem-combo")

	var hole := _place_hole(890.0, 598.0)
	_player.position = Vector2(700, 285)
	await _frames(2)
	hole.position.x = 480.0
	await _frames(2)
	_check(_score.get_score() == 15 and _score.get_current_combo() == 1, "Buraco real concede 15 e um incremento")
	_check(_has_gain("+15") and _hud.visible and _hud.get_node("Count").text == "01", "Entrada do HUD e etiqueta do valor efetivo")
	await _frames(11)
	await _capture("01-primeira-esquiva")
	hole.position.x = 880.0
	await _frames(2)
	hole.position.x = 485.0
	await _frames(2)
	_check(_score.get_current_combo() == 1, "Reentrada mantém ocorrência fechada")
	hole.position.x = 920.0
	hole.get_node("ObstaclePass").begin_occurrence()
	await _frames(1)
	hole.position.x = 480.0
	await _frames(2)
	_check(_score.get_current_combo() == 2, "Reaproveitamento explícito conta uma nova ocorrência")
	hole.queue_free()

	_check(_score.award(OBSTACLE, 50) == 50 and _score.get_combo_progress() == 0.6, "Terceira esquiva preenche 3 de 5")
	_check(_score.award(OBSTACLE, 50) == 50 and _score.get_combo_multiplier() == 1.0, "Quarta esquiva ainda vale 1×")
	_check(_score.award(OBSTACLE, 15) == 23 and _score.get_combo_multiplier() == 1.5, "Quinta esquiva já vale 1,5×")
	_check(_has_gain("+23"), "Texto flutuante arredondado")
	await _frames(22)
	await _capture("02-faixa-um-e-meio")
	_effects.activate_double_points(10.0)
	_check(_score.award(OBSTACLE, 15) == 45 and _has_gain("+45"), "Double Points multiplica antes do arredondamento")
	_effects.activate_double_points(0.025)
	await _frames(4)
	_check(_score.award(OBSTACLE, 50) == 75, "Double Points expirado no momento do ganho")
	_check(is_equal_approx(_score.get_combo_progress(), 0.4), "Sétima esquiva preenche 2 de 5")
	for count in range(8, 21):
		var multiplier := 1.5 if count < 10 else 2.0 if count < 20 else 3.0
		_check(_score.award(OBSTACLE, 50) == roundi(50 * multiplier), "Ganho correto na esquiva %d" % count)
		if count == 14:
			_check(is_equal_approx(_score.get_combo_progress(), 0.4), "Décima quarta esquiva preenche 4 de 10")
			await _frames(22)
			await _capture("03-faixa-dois")
	await _frames(22)
	_check(_hud.get_node("Caption").text == "MULTIPLICADOR MÁXIMO" and _score.get_combo_progress() == 1.0, "Faixa máxima indicada")
	for count in range(21, 101):
		_score.award(OBSTACLE, 15)
	_check(_score.get_current_combo() == 100 and _score.get_combo_multiplier() == 3.0, "Contador contínuo acima de 20")
	_check(_hud.get_node("Count").text == "100", "HUD acompanha várias esquivas no mesmo quadro")

	_score.set_source_enabled(OBSTACLE, false)
	_check(_score.award(OBSTACLE, 50) == 0 and _score.get_current_combo() == 100, "Fonte desativada não dá combo")
	_score.set_source_enabled(OBSTACLE, true)
	_check(_score.award(OBSTACLE, -2) == 0 and _score.get_current_combo() == 100, "Valor inválido não dá combo")
	var abandoned := _place_hole(900.0, 598.0)
	await _frames(1)
	abandoned.position.x = 470.0
	abandoned.queue_free()
	await _frames(2)
	_check(_score.get_current_combo() == 100, "Remoção antes de concluir não premia")

	var pause_menu := _level.get_node("HUD/PauseMenu")
	var event := InputEventAction.new()
	event.action = &"pausar"
	event.pressed = true
	pause_menu._input(event)
	await _frames(70)
	_check(paused and _score.get_current_combo() == 100, "Pausa preserva a sequência")
	pause_menu._input(event)
	await _frames(130)
	_check(not paused and _score.get_current_combo() == 100, "Espera após pausa não expira")

	_level._ao_chegar_na_esquina(null, false)
	await _frames(8)
	_check(_level.em_batalha and _score.get_current_combo() == 100 and _hud.visible, "Semáforo mantém a sequência visível")
	await _capture("05-semaforo", true)
	var before := _score.get_score()
	var enemies := _level.get_node("Inimigos")
	if enemies.get_child_count() > 0:
		enemies.get_child(0).take_damage(999)
	await _frames(90)
	_check(_score.get_score() == before + 100 and _score.get_current_combo() == 100, "Inimigo real recebe pontuação normal")
	_effects.activate_double_points(10.0)
	_check(_score.award(ENEMY) == 200 and _score.get_current_combo() == 100, "Combate com Double Points mantém sua regra")
	_effects.clear_effects()

	_level._finalizar_sessao_semaforo()
	_check(not _level.em_batalha and _score.get_current_combo() == 100, "Volta à corrida com sequência intacta")
	_level._ao_chegar_na_esquina(null, false)
	before = _score.get_score()
	_player.take_damage(1)
	_check(_score.get_current_combo() == 0 and _score.get_best_combo() == 100, "Dano efetivo no semáforo preserva o maior combo")
	_check(_score.get_score() == before and _hud.get_node("Loss").visible, "Dano conserva pontos e dispara quebra")
	await _frames(6)
	await _capture("06-perda-no-semaforo", true)
	_level._finalizar_sessao_semaforo()
	_check(_level.em_reta_final, "Segundo semáforo libera a reta final")
	_level.get_node("CarSpawnManager").stop_spawning()
	_level.ate_obstaculo = 9999.0

	# A passagem real durante i-frames reconstrói o combo com a perda ainda na tela.
	var clean := _place_hole(900.0, 598.0)
	_player.position = Vector2(700, 285)
	await _frames(2)
	clean.position.x = 470.0
	await _frames(2)
	_check(_score.get_current_combo() == 1 and _hud.visible and not _hud.get_node("Loss").visible, "Esquiva na reta final e reentrada durante o efeito de perda")
	clean.queue_free()
	var health := int(_player.health)
	_player.take_damage(1)
	_check(_player.health == health and _score.get_current_combo() == 1, "i-frames ignoram tentativa de dano")
	_effects.restore_heart()
	_check(_player.health >= health and _score.get_current_combo() == 1, "Cura preserva o combo")
	_effects.activate_invincibility(10.0)
	_player.position = Vector2(700, 612)
	var touched := _place_hole(880.0, 598.0)
	await _frames(2)
	touched.position.x = 465.0
	await _frames(2)
	_check(_score.get_current_combo() == 1, "Varredura de contato protegido invalida a esquiva")
	touched.queue_free()
	await _frames(51)
	health = int(_player.health)
	_player.take_damage(1)
	_check(_player.health == health and _score.get_current_combo() == 1, "Invencibilidade preserva o combo")
	_effects.clear_effects()
	_player.dashing = true
	_player.take_damage(1)
	_player.dashing = false
	_check(_player.health == health and _score.get_current_combo() == 1, "Proteção do dash preserva o combo")
	_player.take_damage(1)
	_check(_player.health == health - 1 and _score.get_current_combo() == 0, "Dano efetivo durante a corrida zera a sequência")
	await _frames(37)
	_check(not _hud.visible, "Fim da animação de perda oculta o HUD")

	before = _score.get_score()
	_level._concluir()
	var victory := _score.finish_victory(_player.took_damage)
	_check(victory.best_combo == 100 and victory.reached_max_combo_tier and victory.final_score == before, "Vitória congela recorde e total após sofrer dano")
	_check(_score.award(OBSTACLE, 100) == 0 and _score.get_current_combo() == 0, "Conclusão congela a pontuação e novas esquivas")
	for frame in 220:
		if _level.get_node_or_null("Results") != null:
			break
		await process_frame
	var results := _level.get_node_or_null("Results")
	_check(results != null, "Saída real da fase abre resultados")
	if results != null:
		var best: Label = results.get_node("%BestComboValue")
		_check(best.is_visible_in_tree() and best.text == "100 ESQUIVAS", "Resultados exibem a maior sequência")
		_check(best.get_theme_color("font_color") == results.gold, "Recorde da faixa máxima em dourado")
		await _frames(42)
		await _capture("07-resultados")
	await _unload_level()


func _test_level_four() -> void:
	await _start_level(4)
	_check(_score.get_current_combo() == 0 and _score.get_best_combo() == 0, "Outra fase começa sem estado residual")
	Input.action_press(&"mover_tras")
	for frame in 185:
		await process_frame
		if _player.is_on_floor() and absf(_player.velocity.x - 100.0) < 0.5:
			break
	_player.position.x = 570.0
	await _frames(1)
	var manager := _level.get_node("CarSpawnManager")
	for count in 20:
		_score.award(OBSTACLE, 50)
	var before := _score.get_score()
	var pickup := DOUBLE_POINTS.instantiate() as Area2D
	pickup.position = _player.position
	_level.get_node("Coletas").add_child(pickup)
	await _frames(3)
	_check(_effects.double_points_remaining > 0.0 and _score.get_current_combo() == 20, "Coleta real de Double Points preserva a sequência")
	var bus := BUS.instantiate() as AnimatableBody2D
	bus.CAR_SPEED = 740.0
	var edges: Vector2 = manager._get_horizontal_collision_bounds(bus)
	var capsule := _player.get_node("CollisionShape2D") as CollisionShape2D
	var right := (capsule.global_transform * capsule.shape.get_rect()).end.x
	bus.position = Vector2(right - edges.x + (bus.CAR_SPEED + 100.0) * 30.0 / 60.0, 497.0)
	_level.get_node("Trafego").add_child(bus)
	Input.action_press(&"pular")
	for frame in range(1, 150):
		await process_frame
		if frame == 2 or frame == 24:
			Input.action_release(&"pular")
		if frame == 22:
			Input.action_press(&"pular")
		if _score.get_current_combo() == 21:
			break
	Input.action_release(&"pular")
	Input.action_release(&"mover_tras")
	_check(_score.get_score() == before + 600 and _score.get_current_combo() == 21 and _player.health == 6, "Pulo duplo real sobre ônibus UFPel vale 600 pontos")
	_check(_has_gain("+600") and _hud.get_node("Multiplier").text == "x3", "Mesmo ganho no placar e no texto flutuante")
	await _capture("04-onibus-x3-double-points", true)

	# A segunda passagem usa a mesma fase e um veículo de produção.
	await _frames(2)
	_player.position = Vector2(690, 210)
	_player.velocity = Vector2.ZERO
	Input.action_press(&"mover_tras")
	_effects.clear_effects()
	var car := CAR.instantiate() as AnimatableBody2D
	edges = manager._get_horizontal_collision_bounds(car)
	right = (capsule.global_transform * capsule.shape.get_rect()).end.x
	car.position = Vector2(right - edges.x + 160.0, 497.0)
	_level.get_node("Trafego").add_child(car)
	before = _score.get_score()
	await _frames(48)
	Input.action_release(&"mover_tras")
	_check(_score.get_score() == before + 150 and _score.get_current_combo() == 22, "Carro real usa a mesma fonte e multiplica uma vez")
	before = _score.get_score()
	_player.take_damage(1)
	_check(_score.get_current_combo() == 0 and _score.get_score() == before, "Jogador da katana também perde combo somente após receber dano")
	_score.award(OBSTACLE, 15)
	_player.die()
	_check(_score.get_current_combo() == 0 and _score.get_best_combo() == 22, "Morte direta encerra combo, preservando a melhor marca")
	_check(_score.award(OBSTACLE, 15) == 0, "Derrota congela a fonte de esquiva")
	await _unload_level()


func _test_boss_results() -> void:
	for phase in [3, 5]:
		await _start_level(phase)
		_check(not _hud.visible and _score.get_current_combo() == 0, "HUD oculto na fase %d" % phase)
		_effects.activate_double_points(10.0)
		var hit := _score.award(&"boss_hit")
		var victory := _score.finish_victory(false)
		_check(hit == _level.points_per_boss_hit, "Double Points mantém a regra do chefe na fase %d" % phase)
		_check(victory.final_score == hit * 2 and victory.perfect_run, "Perfect Run mantém a regra na fase %d" % phase)
		var results: CanvasLayer = load(RESULTS_PATH).instantiate()
		_level.add_child(results)
		var leaderboard = load(LEADERBOARD_PATH)
		results.present(leaderboard.Run.from_victory("level_%d" % phase, victory), phase, "Chefe", false)
		_check(not results.get_node("%BestCombo").visible, "Resultados do chefe omitem combo vazio")
		await _unload_level()


func _test_restart_and_menu() -> void:
	await _start_level(2)
	_score.award(OBSTACLE, 50)
	_score.reset()
	_check(_score.get_score() == 0 and _score.get_current_combo() == 0 and _score.get_best_combo() == 0, "Reinício explícito zera as estatísticas")
	_score.award(OBSTACLE, 50)
	_level._reiniciar()
	await _frames(3)
	var score: ScoreSystem = current_scene.get_node("HUD/ScoreSystem")
	_check(score.get_current_combo() == 0 and score.get_best_combo() == 0, "Recarregar a fase zera as estatísticas")
	score.award(OBSTACLE, 50)
	current_scene.get_node("HUD/PauseMenu")._return_to_menu()
	await _frames(3)
	_check(current_scene.name == &"MenuPrincipal" or current_scene.scene_file_path.ends_with("menu_principal.tscn"), "Pausa retorna ao menu principal")
	_check(get_first_node_in_group("score_system") == null, "Menu sem placar residual da tentativa")


func _test_ranking(writing: bool) -> void:
	var expected_dir := OS.get_environment("DAYDREAM_COMBO_TEST_USER_DIR").replace("\\", "/")
	if expected_dir.is_empty() or expected_dir != OS.get_user_data_dir():
		_check(false, "Informe um user:// isolado em DAYDREAM_COMBO_TEST_USER_DIR")
		return
	if writing:
		_check(not FileAccess.file_exists("user://global_ranking.json"), "Perfil isolado inicia sem ranking")
		if _failures > 0:
			return
		var leaderboard = load(LEADERBOARD_PATH)
		_check(leaderboard.Run.new("level_2", 500).register("OLD") == OK, "Registro anterior no perfil de teste")
		var result := ScoreSystem.Victory.new(500, 99999, false, 30, true)
		var run = leaderboard.Run.from_victory("level_2", result)
		_check(run.position == 2 and run.victory.best_combo == 30, "Empate por score preserva o registro anterior")
		_check(run.register("NEW") == OK, "Novo resultado gravado")
	else:
		var entries: Array = root.get_node("SaveManager").get_ranking(2)
		_check(entries.size() == 2 and entries[0].initials == "OLD" and entries[1].initials == "NEW", "Reabertura preserva ambos os registros e a ordem do empate")
		var persisted := FileAccess.get_file_as_string("user://global_ranking.json")
		_check(not persisted.contains("combo"), "Maior combo fica fora do arquivo de ranking")


func _make_score(rules: DodgeComboRules) -> ScoreSystem:
	var score := ScoreSystem.new()
	var source := ScoreSource.new()
	source.id = OBSTACLE
	score.sources = [source]
	score.combo_configuration = rules
	root.add_child(score)
	return score


func _start_level(phase: int) -> void:
	var scene: PackedScene = load("res://Scenes/Fases/Level_%d.tscn" % phase)
	_level = scene.instantiate()
	var manager := _level.get_node_or_null("CarSpawnManager")
	if manager != null:
		manager.auto_start = false
	root.add_child(_level)
	current_scene = _level
	_player = _level.get_node("Player")
	_score = _level.get_node("HUD/ScoreSystem")
	_hud = _level.get_node("HUD/DodgeCombo")
	_effects = _player.get_node("PowerUps")
	if phase == 4:
		_level.get_node("Interface/ShurikenPopup")._dismiss()
	if manager != null and phase != 1:
		manager.stop_spawning()
		_level.ate_obstaculo = 9999.0
		_level.ate_coleta = 9999.0
	await _frames(2)


func _unload_level() -> void:
	current_scene = null
	_level.queue_free()
	await _frames(2)


func _place_hole(x: float, y: float) -> Area2D:
	var hole := HOLE.instantiate() as Area2D
	hole.position = Vector2(x, y)
	_level.get_node("Trafego").add_child(hole)
	return hole


func _has_gain(message: String) -> bool:
	for child: Node in _level.get_node("HUD").get_children():
		if child is Label and child.text == message:
			return true
	return false


func _capture(name: String, crt := false) -> void:
	if not _capture_enabled:
		return
	root.get_node("CRTEffect").crt_enabled = crt
	await RenderingServer.frame_post_draw
	var screenshot := root.get_texture().get_image()
	var prefix := "960-" if "--small" in OS.get_cmdline_user_args() else ""
	_check(screenshot.save_png("%s/%s%s.png" % [CAPTURES, prefix, name]) == OK, "Captura %s" % name)
	root.get_node("CRTEffect").crt_enabled = false


func _frames(amount: int) -> void:
	for frame in amount:
		await process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
