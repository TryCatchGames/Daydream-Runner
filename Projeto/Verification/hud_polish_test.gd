extends SceneTree
## Defina APPDATA para um diretório de teste novo e DAYDREAM_HUD_TEST_USER_DIR
## para o user:// desse perfil. Execute com --fixed-fps 60 e --script.
## Use -- --shuriken-only para testar somente as cargas.
## Use -- --layout-only para testar somente o layout das cinco fases.
## Use -- --structure-only para checar as cenas sem iniciar as fases.
## Com renderização, --capture [--small ou --fullscreen] salva capturas.

const MENU := "res://Scenes/Menus/menu_principal.tscn"
const SLOTS := "res://Scenes/Menus/selecionar_save.tscn"
const PHASE := "res://Scenes/Fases/Level_%d.tscn"
const CAPTURES := "res://.godot/polimento-hud/capturas"
const OBSTACLE := &"obstacle_cleared"
const SCORE := "HUD/ScoreSystem"
const GAME_OVER := "HUD/GameOver"
const VITALS := "HUD/Vitals/"
const PICKUPS := "res://Scenes/PowerUps/%s.tscn"
const SECONDARY_HUD := [
	"Interface/Aviso", "Interface/Aviso", "BossHUD/BossHealth", "Interface/Aviso", "BossHUD/Health",
]
const PHASE_NAMES := [
	"TUTORIAL", "IDA À ESCOLA", "JANELA DA ESCOLA", "A VOLTA PARA CASA", "JANELA DE CASA",
]

var _checks := 0
var _failures := 0
var _capture := false
var _prefix := ""
var _saves: Node
var _crt: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var expected := OS.get_environment("DAYDREAM_HUD_TEST_USER_DIR").replace("\\", "/")
	if expected.is_empty() or expected != OS.get_user_data_dir():
		push_error("Use APPDATA isolado e informe o user:// em DAYDREAM_HUD_TEST_USER_DIR.")
		quit(1)
		return
	_saves = root.get_node("SaveManager")
	_crt = root.get_node("CRTEffect")
	var args := OS.get_cmdline_user_args()
	_capture = "--capture" in args and DisplayServer.get_name() != "headless"
	if _capture:
		if "--fullscreen" in args:
			root.mode = Window.MODE_FULLSCREEN
			_prefix = "fullscreen-"
		else:
			root.mode = Window.MODE_WINDOWED
			root.borderless = true
			root.size = Vector2i(960, 540) if "--small" in args else Vector2i(1280, 720)
			root.move_to_center()
			_prefix = "%d-" % root.size.x
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURES))
		print("HUD: janela %s, modo %s, viewport %s" % [
			root.size, root.mode, root.get_visible_rect().size,
		])
	_crt.crt_enabled = false
	if "--structure-only" in args:
		_test_hud_structure()
	elif "--shuriken-only" in args:
		await _test_shuriken_charges()
	else:
		_test_hud_structure()
		await _test_hud_layout()
		if "--layout-only" not in args:
			await _test_campaign()
			await _test_running_hud()
			await _test_bosses()
	print("POLIMENTO HUD: %d verificações, %d falhas" % [_checks, _failures])
	quit(int(_failures > 0))


func _test_hud_structure() -> void:
	# Qualquer bloco abaixo do HUD permite serializar propriedades dos filhos compartilhados.
	var internal_override := RegEx.create_from_string(
		'(?m)^\\[(?:node [^\\r\\n]* parent|editable path)="HUD(?:/[^"]*)?"[^\\r\\n]*\\]'
	)
	for phase in range(1, 6):
		var path := PHASE % phase
		var contents := FileAccess.get_file_as_string(path)
		_check(not contents.is_empty(), "Leitura de " + path)
		var overrides := internal_override.search_all(contents)
		for entry in overrides:
			printerr("%s: %s" % [path, entry.get_string()])
		_check(overrides.is_empty(), "%s configura o HUD somente pela raiz da instância" % path)


func _test_hud_layout() -> void:
	_saves.start_temporary_campaign()
	for phase in range(1, 6):
		if phase == 4:
			_saves.complete_stage(3, 0)
		change_scene_to_file(PHASE % phase)
		await scene_changed
		var hud := current_scene.get_node("HUD")
		var label := "Fase %d" % phase
		_check_hud_positions(hud, label + " ao entrar", false)
		await _frames(5)
		_check_hud_positions(hud, label + " após o layout")
		var header := hud.get_node("PhaseHeader") as HudNotice
		_check(
			header.text == PHASE_NAMES[phase - 1] and header.icon != null
			and header.icon == hud.get("phase_icon") and header.accent == hud.get("phase_accent"),
			label + " mostra nome, ícone e cor definidos na instância"
		)
		if phase in [1, 2, 4]:
			var survival := current_scene.get_node("SobrevivenciaForaDaTela")
			_check(
				survival.get("indicador") == hud.get_node("PortadoCarro/OffscreenIndicator"),
				label + " mantém a conexão com o indicador de saída da tela"
			)
		var notice := current_scene.get_node(SECONDARY_HUD[phase - 1]) as Control
		_check(
			is_equal_approx(notice.global_position.y, 97.0)
			and is_equal_approx(notice.get_global_rect().get_center().x, root.get_visible_rect().get_center().x),
			label + " mantém o aviso ou barra do chefe abaixo do cabeçalho (%s)" % notice.get_global_rect()
		)

		var player := current_scene.get_node("Player")
		if phase == 4:
			await _tap(KEY_ENTER)
			for frame in 120:
				if current_scene.esteira.scrolling_enabled:
					break
				await process_frame
			_check(player.is_physics_processing() and current_scene.esteira.scrolling_enabled, label + " inicia a corrida")

		var score: ScoreSystem = current_scene.get_node(SCORE)
		var combo := hud.get_node("DodgeCombo") as Control
		var combo_expected := phase in [1, 2, 4]
		_check(not combo.visible, label + " começa sem combo visível")
		_check(score.award(ScoreSystem.ENEMY_SOURCE, 100) > 0, label + " recebe pontos")
		await _frames(3)
		var value := hud.get_node("Score/Contents/Value") as Label
		_check(value.text == score.format_score(), label + " atualiza o valor exibido")
		_check_hud_positions(hud, label + " após pontuar")
		_check(not combo.visible, label + " mantém o combo oculto ao pontuar fora de uma esquiva")

		if combo_expected:
			for dodge in 5:
				score.award(OBSTACLE, 50)
			await _frames(18)
			_check(combo.visible and score.get_current_combo() == 5, label + " mostra o combo")
			_check_hud_positions(hud, label + " com combo")
			await _capture_frame("layout-fase-%d-combo" % phase)

		_crt.crt_enabled = true
		await _frames(2)
		_check_hud_positions(hud, label + " com CRT")
		await _capture_frame("layout-fase-%d-crt" % phase)
		_crt.crt_enabled = false

		if combo_expected:
			player.take_damage(1)
			await _frames(4)
			_check(score.get_current_combo() == 0 and combo.get_node("Loss").visible, label + " exibe a perda do combo")
			_check_hud_positions(hud, label + " ao perder o combo")
			await _frames(36)
			_check(not combo.visible, label + " oculta o combo após a perda")
			_check_hud_positions(hud, label + " com combo oculto")

		var shuriken := hud.get_node("Vitals/ShurikenCharges") as Control
		_check(shuriken.visible == (phase >= 4), label + " preserva a visibilidade das shurikens")
		var effects := player.get_node("PowerUps") as PlayerPowerUps
		effects.activate_double_points(2.0)
		effects.activate_invincibility(2.0)
		effects.activate_offensive_dash(2.0, 1)
		await _frames(12)
		_check_hud_positions(hud, label + " com power-ups")
		var powers := hud.get_node("Vitals/PowerUpStatus") as VBoxContainer
		var previous := shuriken if shuriken.visible else hud.get_node("Vitals/Vida") as Control
		for card: Control in powers.get_children():
			_check(
				card.is_visible_in_tree() and is_equal_approx(card.global_position.x, 54.0)
				and is_equal_approx(card.global_position.y, previous.get_global_rect().end.y + 6.0)
				and root.get_visible_rect().encloses(card.get_global_rect()),
				label + " mantém %s alinhado abaixo do indicador anterior" % card.name
			)
			previous = card
		await _capture_frame("layout-fase-%d-power-ups" % phase)
		if phase in [1, 4] and _capture:
			_crt.crt_enabled = true
			await _capture_frame("layout-fase-%d-power-ups-crt" % phase)
			_crt.crt_enabled = false
	_saves.end_temporary_campaign()


func _check_hud_positions(hud: Node, moment: String, frame_sorted := true) -> void:
	var viewport := root.get_visible_rect()
	var header := hud.get_node("PhaseHeader") as Control
	var frame := header.get_node("Frame") as Control
	var score_panel := hud.get_node("Score") as Control
	var combo := hud.get_node("DodgeCombo") as Control
	var score_rect := score_panel.get_global_rect()
	var combo_rect := combo.get_global_rect()
	_check(
		is_equal_approx(header.global_position.y, 54.0)
		and is_equal_approx(header.get_global_rect().get_center().x, viewport.get_center().x),
		moment + " centraliza o cabeçalho na margem de 54 px (%s)" % header.get_global_rect()
	)
	if frame_sorted:
		var frame_rect := frame.get_global_rect()
		_check(
			frame.is_visible_in_tree() and absf(frame_rect.get_center().x - viewport.get_center().x) <= 0.5
			and frame_rect.position.y >= 54.0 and viewport.encloses(frame_rect),
			moment + " exibe a moldura centralizada abaixo da borda superior (%s)" % frame_rect
		)
	_check(
		score_panel.is_visible_in_tree()
		and score_rect.is_equal_approx(Rect2(viewport.end.x - 298.0, 54.0, 226.0, 70.0))
		and viewport.encloses(score_rect),
		moment + " mantém o placar a 54 px do topo e 72 px da direita (%s)" % score_rect
	)
	_check(
		combo_rect.is_equal_approx(Rect2(viewport.end.x - 298.0, 131.0, 226.0, 83.0))
		and viewport.encloses(combo_rect) and is_equal_approx(combo_rect.position.x, score_rect.position.x)
		and is_equal_approx(combo_rect.position.y - score_rect.end.y, 7.0),
		moment + " mantém o combo alinhado a 7 px do placar (%s)" % combo_rect
	)
	var vitals := hud.get_node("Vitals") as Control
	var life := vitals.get_node("Vida") as Control
	var shuriken := vitals.get_node("ShurikenCharges") as Control
	if frame_sorted:
		var frame_rect := frame.get_global_rect()
		_check(
			not frame_rect.intersects(vitals.get_global_rect())
			and not frame_rect.intersects(score_rect) and not frame_rect.intersects(combo_rect),
			moment + " mantém o cabeçalho separado dos painéis laterais"
		)
	_check(
		vitals.global_position.is_equal_approx(Vector2(54, 54)) and life.global_position == vitals.global_position
		and viewport.encloses(life.get_global_rect()),
		moment + " mantém a vida na margem original"
	)
	if shuriken.visible:
		_check(
			is_equal_approx(shuriken.global_position.x, 54.0)
			and is_equal_approx(shuriken.global_position.y, life.get_global_rect().end.y + 6.0)
			and viewport.encloses(shuriken.get_global_rect()),
			moment + " mantém as shurikens abaixo da vida"
		)


func _test_campaign() -> void:
	await _open(MENU)
	await _capture_frame("00-menu")
	await _click(current_scene.get_node("Jogar"))
	await _frames(5)
	_check(current_scene.scene_file_path == PHASE % 1 and _saves.active_slot_id == 0, "Jogar abre Tutorial com slots vazios")
	_check(_snapshot_slots() == ["", "", ""], "Tutorial temporário não cria arquivo de slot")
	await _capture_frame("01-tutorial")
	var score: ScoreSystem = current_scene.get_node(SCORE)
	score.award(OBSTACLE, 50)
	current_scene._concluir_fase()
	await _frames(105)
	var popup := current_scene.get_node("Interface/RankingPopup")
	_check(popup.visible, "Conclusão do tutorial exibe instrução de ranking")
	await _tap(KEY_ENTER)
	await _frames(6)
	var results := current_scene.get_node("Results")
	var initials: LineEdit = results.get_node("%Initials")
	initials.text = "HUD"
	initials.text_changed.emit(initials.text)
	results.get_node("%Save").pressed.emit()
	_check(_saves.get_ranking(1).size() == 1 and _saves.get_stage_score(1) == 100, "Perfect Run e ranking explícito na campanha sem slot")
	results.get_node("%Continue").pressed.emit()
	await _frames(220)
	_check(current_scene.scene_file_path == PHASE % 2 and _saves.is_stage_unlocked(2), "Resultados e transição normal para a Fase 2")
	await _complete_campaign()
	_check(_snapshot_slots() == ["", "", ""], "Vitórias temporárias deixam os três slots vazios")

	await _open(MENU)
	_check(not _saves.shuriken_unlocked and _saves.get_stage_score(1) == 0, "Menu encerra o estado temporário")
	current_scene.get_node("CarregarJogo").pressed.emit()
	await _frames(5)
	_check(current_scene.scene_file_path == SLOTS, "Carregar abre os locais de salvamento")
	var cards := current_scene.get_node("CenterContainer/Slots")
	cards.get_child(0).primary.pressed.emit()
	await _frames(5)
	_check(_saves.active_slot_id == 1 and _saves.slot_has_data(1), "Carregar inicia e grava em slot vazio escolhido")
	_saves.complete_stage(1, 100)
	for slot in [2, 3]:
		_saves.select_slot(slot)
		_saves.on_stage_started(slot + 1)
	var before := _snapshot_slots()

	await _open(MENU)
	current_scene.get_node("Jogar").pressed.emit()
	await _frames(6)
	_check(current_scene.scene_file_path == PHASE % 1 and _saves.active_slot_id == 0, "Jogar inicia sem slot quando todos estão ocupados")
	var player := current_scene.get_node("Player")
	player.die()
	await _frames(37)
	_check(current_scene.get_node(GAME_OVER).get_node("%Retry").has_focus(), "Game Over focaliza o botão primário")
	await _tap(KEY_ENTER)
	await _frames(7)
	_check(is_instance_valid(current_scene.get_node("Player")) and not current_scene.get_node(GAME_OVER).visible, "Enter reinicia a tentativa temporária")
	current_scene.get_node("HUD/PauseMenu")._return_to_menu()
	await _frames(6)
	_check(_snapshot_slots() == before, "Jogar, morrer, reiniciar e sair preservam os bytes dos slots")
	current_scene.get_node("CarregarJogo").pressed.emit()
	await _frames(4)
	var delete_dialog := current_scene.get_node("DeleteDialog")
	var spare_slot := current_scene.get_node("CenterContainer/Slots").get_child(2)
	spare_slot.erase.pressed.emit()
	_check(delete_dialog.visible and _snapshot_slots() == before, "Apagar pede confirmação antes de escrever")
	delete_dialog.get_node("%OK").pressed.emit()
	_check(not delete_dialog.visible and _snapshot_slots() == before, "Cancelar preserva o slot escolhido")
	current_scene.get_node("CenterContainer/Slots").get_child(0).primary.pressed.emit()
	await _frames(5)
	_check(current_scene.scene_file_path == PHASE % 2 and _saves.active_slot_id == 1, "Carregar continua campanha persistente na fase salva")
	_saves.clear_active_slot()


func _complete_campaign() -> void:
	var stage := current_scene
	stage._concluir()
	stage.get_node("Player").position.x = 1450.0
	if not await _advance_results(3):
		return
	stage = current_scene
	var boss: Boss1 = stage.get_node("Boss1")
	boss.take_damage(boss.health)
	for frame in 360:
		if stage.get_node_or_null("ShurikenPickup") != null:
			break
		await process_frame
	var reward := stage.get_node_or_null("ShurikenPickup") as Area2D
	_check(reward != null, "Vitória da Fase 3 cria a shuriken de recompensa")
	if reward == null:
		return
	stage.get_node("Player").global_position = reward.global_position
	if not await _advance_results(4):
		return
	_check(_saves.shuriken_unlocked, "Campanha temporária passa pela recompensa da Fase 3")
	await _tap(KEY_ENTER)
	stage = current_scene
	stage._concluir()
	stage.get_node("Player").position.x = 1450.0
	if await _advance_results(5):
		_check(_saves.is_stage_unlocked(5) and _saves.active_slot_id == 0, "Campanha temporária chega à Fase 5 pelo fluxo de resultados")


func _advance_results(next_phase: int) -> bool:
	for frame in 180:
		if current_scene.get_node_or_null("Results") != null:
			break
		await process_frame
	var results := current_scene.get_node_or_null("Results")
	_check(results != null, "Resultados disponíveis antes da Fase %d" % next_phase)
	if results == null:
		return false
	results.get_node("%Continue").pressed.emit()
	await _frames(220)
	var advanced := current_scene.scene_file_path == PHASE % next_phase
	_check(advanced, "Transição para a Fase %d" % next_phase)
	return advanced


func _test_running_hud() -> void:
	await _open(PHASE % 2)
	await _capture_frame("02-ida-escola")
	var stage := current_scene
	stage._ao_chegar_na_esquina(null, true)
	stage.restante = 4.0
	stage._atualizar_aviso()
	await _frames(3)
	var aviso: HudNotice = stage.get_node("Interface/Aviso")
	_check("00:04" in aviso.text and aviso.visible, "Aviso do semáforo usa a contagem real")
	_check("#ff9da8" in aviso.get_node("Frame/Row/Value").text, "Últimos segundos recebem destaque visual")
	var player: CharacterBody2D = stage.get_node("Player")
	var clock := load(PICKUPS % "ExtraTime").instantiate() as Area2D
	clock.position = player.position
	stage.get_node("Coletas").add_child(clock)
	await _frames(4)
	_check(stage.restante > 12.0 and "00:14" in aviso.text, "Coleta do relógio atualiza o aviso imediatamente")
	await _capture_frame("03-semaforo")
	if _capture:
		await _frames(78)
		await _capture_frame("04-combate-semaforo")
	var score: ScoreSystem = stage.get_node(SCORE)
	score.award(OBSTACLE, 100)
	player.die()
	await _frames(33)
	_check(stage.get_node(GAME_OVER).visible, "Game Over no semáforo")

	await _open(PHASE % 4)
	await _tap(KEY_ENTER)
	stage = current_scene
	player = stage.get_node("Player")
	player.set_physics_process(false)
	var effects: PlayerPowerUps = player.get_node("PowerUps")
	var life: Control = stage.get_node(VITALS + "Vida")
	var slots := life.get_node("Hearts")
	var first_slot := slots.get_child(0) as Control
	var first_heart := first_slot.get_child(0) as TextureRect
	var origin := first_slot.position
	var idle_before := first_heart.position.y
	await _frames(18)
	_check(first_slot.position == origin and first_heart.position.y != idle_before, "Idle move o sprite sem realocar o slot")
	await _tap(KEY_ESCAPE)
	var paused_y := first_heart.position.y
	await _frames(12)
	_check(paused and first_heart.position.y == paused_y, "Pausa congela a animação do coração")
	await _tap(KEY_ESCAPE)
	_check(not paused, "ESC retoma a fase")
	score = stage.get_node(SCORE)
	var score_panel := stage.get_node("HUD/Score") as Control
	var score_origin := score_panel.position
	await _capture_frame("05-volta-sem-combo")
	for count in 20:
		score.award(OBSTACLE, 50)
	await _frames(25)
	_check(score.get_current_combo() == 20 and score_panel.position == score_origin, "Combo máximo não desloca o placar")
	await _capture_frame("06-volta-combo-maximo")

	player.take_damage(3)
	await _frames(7)
	await _capture_frame("07-combo-perdido")
	await _frames(33)
	_check(slots.get_child(1).get_child(0).texture == preload("res://Sprites/HUD/half_heart.png"), "Dano exibe meio coração após o piscar")
	_check(slots.get_child(2).get_child(0).texture == preload("res://Sprites/HUD/empty_heart.png"), "Dano exibe coração vazio")
	_check(score.get_best_combo() == 20 and score.get_current_combo() == 0, "Feedback de combo perdido preserva a melhor marca")
	await _capture_frame("07a-dano")
	var heart := load(PICKUPS % "ExtraHeart").instantiate() as Area2D
	heart._collect(player)
	await _frames(3)
	_check(player.get("health") == 5, "Cura real usa o sistema existente")
	effects.restore_heart()
	effects.restore_heart()
	await _frames(3)
	_check(slots.get_child_count() == 4, "Coração extra cresce no layout")
	effects.max_extra_hearts = 4
	for extra in 3:
		effects.restore_heart()
	await _frames(4)
	_check(slots.get_child_count() == 7 and slots.get_child(6).position.y > first_slot.position.y, "Mais de seis corações ocupam uma segunda linha")
	await _capture_frame("07c-vida-extra")
	player.set("health", 8)
	player.health_changed.emit(8, 8)
	await _frames(4)

	var shuriken: Control = stage.get_node(VITALS + "ShurikenCharges")
	player._pending_shuriken_slot = 0
	player.atirar()
	_check(shuriken.visible, "HUD de shurikens visível na Fase 4")
	_check_shuriken_progress([1.0, 1.0, 1.0, 0.0], "Disparo consome o último ícone imediatamente")

	var double_points := load(PICKUPS % "DoublePoints").instantiate() as Area2D
	double_points._collect(player)
	var invincibility := load(PICKUPS % "Invincibility").instantiate() as Area2D
	invincibility._collect(player)
	var powers := stage.get_node(VITALS + "PowerUpStatus")
	var health: int = player.get("health")
	player.take_damage(1)
	_check(player.get("health") == health, "Invencibilidade bloqueia dano")
	for count in 20:
		score.award(OBSTACLE, 50)
	await _frames(25)
	await _capture_frame("07b-volta-multiplos-efeitos")
	score.max_score = 9007199254740991
	score.award(ScoreSystem.ENEMY_SOURCE, 123456789012345)
	await _frames(25)
	_check(powers.get_node("DoublePoints").visible and powers.get_node("Invincibility").visible, "Dois efeitos ativos coexistem")
	var score_value: Label = score_panel.get_node("Contents/Value")
	_check(score_value.text == score.format_score() and score_value.get_combined_minimum_size().x <= 196.0, "Placar largo exibe o total dentro da moldura")
	_crt.crt_enabled = true
	await _capture_frame("08-volta-crt")
	_crt.crt_enabled = false
	effects.activate_double_points(0.25)
	effects.activate_invincibility(0.25)
	player._update_shuriken_recharges(60.0)
	await _frames(32)
	_check(not powers.get_node("DoublePoints").visible and not powers.get_node("Invincibility").visible, "Renovação curta, expiração e saída das duas cartas")
	_check_shuriken_progress([1.0, 1.0, 1.0, 1.0], "HUD reflete recarga completa")
	_check(shuriken.get_node("Row/Charge4").get_child(1).color == Color("#9be6dc"), "Marca visual indica que a shuriken está disponível")
	var final_score := score.format_score()
	player.take_damage(1)
	_check(score.get_current_combo() == 0 and score.get_best_combo() == 20, "Melhor combo continua registrado antes da derrota")
	player.die()
	await _frames(38)
	var over := stage.get_node(GAME_OVER)
	_check(over.get_node("%Score").text == final_score, "Game Over captura o total real")
	_check(over.get_node("%BestCombo").text == "MELHOR COMBO  20", "Game Over mostra a melhor sequência depois da perda")
	_check(score.award(OBSTACLE, 100) == 0 and score.get_current_combo() == 0, "Derrota bloqueia novos pontos e zera sequência atual")
	await _capture_frame("09-derrota-corrida")
	_crt.crt_enabled = true
	await _capture_frame("10-derrota-crt")
	_crt.crt_enabled = false
	await _tap(KEY_DOWN)
	_check(over.get_node("%Menu").has_focus(), "Teclado navega até Voltar ao menu")
	await _click(over.get_node("%Menu"))
	await _frames(5)
	_check(current_scene.scene_file_path == MENU, "Clique em Voltar ao menu encerra a derrota")


func _test_bosses() -> void:
	for phase in [3, 5]:
		await _open(PHASE % phase)
		var stage := current_scene
		var player := stage.get_node("Player")
		await _frames(31)
		await _capture_frame("boss-%d" % phase)
		var score: ScoreSystem = stage.get_node(SCORE)
		var boss := stage.get_node("Boss1" if phase == 3 else "ChefeFinal")
		if phase == 5:
			var final_boss := boss as InimigoBossFinal
			for frame in 180:
				if final_boss.state != InimigoBossFinal.State.START:
					break
				await process_frame
		boss.take_damage(5.0, player)
		if _capture:
			await _frames(18)
			await _capture_frame("boss-%d-combate" % phase)
		_check(score.get_score() > 0, "Acerto do chefe da fase %d atualiza o placar" % phase)
		player.die()
		await _frames(37)
		var over := stage.get_node(GAME_OVER)
		_check(over.visible and not over.get_node("%BestCombo").visible, "Derrota da fase %d omite esquivas" % phase)
		_check(over.get_node("%Score").text == score.format_score(), "Derrota da fase %d mostra score efetivo" % phase)
		if phase == 5:
			await _capture_frame("11-derrota-chefe")
			await _joy_button(JOY_BUTTON_A)
			await _frames(5)
			_check(is_instance_valid(current_scene.get_node("Player")), "A/Cruz reinicia o chefe")
			current_scene.get_node("Player").die()
			await _frames(37)
			await _joy_button(JOY_BUTTON_B)
		else:
			await _tap(KEY_ESCAPE)
		await _frames(5)
		_check(current_scene.scene_file_path == MENU and not paused, "Cancelar volta ao menu da fase %d" % phase)


func _test_shuriken_charges() -> void:
	await _open(PHASE % 3)
	var player := current_scene.get_node("Player")
	player.executar_disparo(Vector2.UP)
	_check(not player.shooting and player._shuriken_recharge_queue.is_empty(), "Fase 3 bloqueia o disparo")
	_check(not current_scene.get_node(VITALS + "ShurikenCharges").visible, "Fase 3 oculta as cargas")

	await _open(PHASE % 5)
	await _frames(242)
	player = current_scene.get_node("Player")
	_check(current_scene.get_node(VITALS + "ShurikenCharges").visible, "Fase 5 exibe as cargas")
	_check_shuriken_progress([1.0, 1.0, 1.0, 1.0], "Fase 5 começa com quatro cargas cheias")

	# Use a animação e o projétil reais, com avanço controlado da recarga.
	player.set_physics_process(false)
	await _fire_shuriken(player)
	_check_shuriken_progress([1.0, 1.0, 1.0, 0.0], "Primeiro disparo consome a carga à direita")
	await _fire_shuriken(player)
	_check_shuriken_progress([1.0, 1.0, 0.0, 0.0], "Segundo disparo mantém as cargas cheias juntas")
	player._update_shuriken_recharges(3.0)
	_check_shuriken_progress([1.0, 1.0, 0.6, 0.0], "Só a primeira carga vazia progride após três segundos")
	_crt.crt_enabled = true
	await _capture_frame("shuriken-antes-do-disparo")
	await _fire_shuriken(player)
	_check_shuriken_progress([1.0, 0.6, 0.0, 0.0], "Disparo reposiciona a recarga sem perder os 60%")
	await _capture_frame("shuriken-depois-do-disparo")
	await _fire_shuriken(player)
	_check_shuriken_progress([0.6, 0.0, 0.0, 0.0], "Último disparo leva a recarga ativa ao primeiro ícone")
	player.executar_disparo(Vector2.UP)
	_check(not player.shooting and player._pending_shuriken_slot == -1, "Tentativa com todas vazias não inicia disparo")

	player._update_shuriken_recharges(1.99)
	_check_shuriken_progress([0.998, 0.0, 0.0, 0.0], "Carga segue vazia pouco antes dos cinco segundos")
	player._update_shuriken_recharges(player.shuriken_recharge_remaining[0] - 0.00000001)
	_check_shuriken_progress([0.99999994, 0.0, 0.0, 0.0], "Arredondamento não marca a carga como disponível antes da hora")
	player._update_shuriken_recharges(player.shuriken_recharge_remaining[0])
	_check_shuriken_progress([1.0, 0.0, 0.0, 0.0], "Primeira carga termina aos cinco segundos")
	var first_icon := current_scene.get_node(VITALS + "ShurikenCharges/Row/Charge1") as Control
	_check(first_icon.modulate.r > 1.0, "Pulso de recuperação aparece no primeiro ícone")
	player.shuriken_state_changed.connect(
		func(_unlocked: bool, _progress: PackedFloat32Array) -> void:
			_check(first_icon.modulate.r < 1.0, "Pulso de consumo substitui o de recuperação no disparo")
			_check_shuriken_progress([0.0, 0.0, 0.0, 0.0], "Disparo após recuperar a primeira carga esvazia o ícone no mesmo quadro"),
		CONNECT_ONE_SHOT
	)
	await _fire_shuriken(player)
	await _frames(15)
	_check(first_icon.modulate == Color.WHITE, "Pulso de consumo termina sem restaurar o estado anterior")
	_check_shuriken_progress([0.0, 0.0, 0.0, 0.0], "Preenchimento continua vazio após o pulso")

	var expected := [0.0, 0.0, 0.0, 0.0]
	for index in expected.size():
		player._update_shuriken_recharges(2.5)
		expected[index] = 0.5
		_check_shuriken_progress(expected, "Somente a carga %d está pela metade" % (index + 1))
		player._update_shuriken_recharges(2.5)
		expected[index] = 1.0
		_check_shuriken_progress(expected, "Carga %d termina após cinco segundos" % (index + 1))

	await _fire_shuriken(player)
	player.set_physics_process(true)
	await _frames(15)
	await _tap(KEY_ESCAPE)
	var remaining: float = player.shuriken_recharge_remaining[0]
	await _frames(15)
	_check(paused and remaining > 0.0 and player.shuriken_recharge_remaining[0] == remaining, "Recarga congela durante a pausa")
	await _tap(KEY_ESCAPE)
	await _frames(15)
	_check(not paused and player.shuriken_recharge_remaining[0] < remaining, "Recarga continua após retomar")
	player.die()
	await _frames(37)
	_check(current_scene.get_node(GAME_OVER).visible, "Derrota durante a recarga abre o Game Over")
	await _tap(KEY_ENTER)
	await _frames(7)
	_check_shuriken_progress([1.0, 1.0, 1.0, 1.0], "Reinício da Fase 5 restaura as quatro cargas")

	player = current_scene.get_node("Player")
	player.executar_disparo(Vector2.UP)
	_check(player.shooting and not player.shuriken_spawned, "Lançamento aguarda o quadro do projétil")
	player.start_exit_run()
	await _frames(12)
	_check(player._shuriken_recharge_queue.is_empty(), "Interrupção antes do projétil não consome carga")
	await _open(MENU)


func _fire_shuriken(player: Node) -> void:
	var queued_before: int = player._shuriken_recharge_queue.size()
	player.executar_disparo(Vector2.UP)
	var started: bool = player.shooting and not player.shuriken_spawned
	await _frames(1)
	for frame in 45:
		if not player.shooting:
			break
		await process_frame
	_check(
		started and player.shuriken_spawned and not player.shooting
		and player._shuriken_recharge_queue.size() == queued_before + 1,
		"Animação conclui com lançamento efetivo e consome exatamente uma carga"
	)


func _check_shuriken_progress(expected: Array, description: String) -> void:
	var row := current_scene.get_node(VITALS + "ShurikenCharges/Row")
	var matches := true
	for index in expected.size():
		var indicator := row.get_node("Charge%d" % (index + 1))
		var progress: float = indicator.progress
		var mark := indicator.get_child(1) as ColorRect
		var color := Color("#9be6dc") if expected[index] == 1.0 else Color("#554965")
		matches = matches and is_equal_approx(progress, expected[index]) and mark.color == color
	_check(matches, description)


func _snapshot_slots() -> Array[String]:
	var result: Array[String] = []
	for slot in range(1, 4):
		var path := "user://save_slot_%d.json" % slot
		result.append(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	return result


func _open(path: String) -> void:
	change_scene_to_file(path)
	await _frames(5)


func _tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


func _click(button: Button) -> void:
	var pointer := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pointer
	motion.global_position = pointer
	root.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.position = pointer
	press.global_position = pointer
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	await _frames(2)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	await _frames(2)


func _joy_button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	var release := event.duplicate() as InputEventJoypadButton
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


func _capture_frame(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png("%s/%s%s.png" % [CAPTURES, _prefix, name]) == OK, "Captura renderizada de " + name)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _check(passed: bool, description: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FALHA: " + description)
