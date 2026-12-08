extends Node
## Execute com run_leaderboard_test.ps1 para isolar user:// antes de iniciar o jogo.

const Leaderboard := preload("res://Scripts/leaderboard.gd")
const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")
const PHASE := "level_4"
const RANKING_PATH := "user://global_ranking.json"
const LEGACY_PATH := "user://high_scores_level_4.cfg"
const MIXED_JSON := """{
	"version": 1,
	"stage_rankings": {
		"1": [
			{"initials": "ACE", "score": 1200},
			{"initials": "BIG", "score": 9007199254740991},
			{"initials": "EXP", "score": 1.2e3},
			{"initials": "TXT", "score": "5000"},
			{"initials": "YES", "score": true},
			{"initials": "MIS"},
			{"initials": "NUL", "score": null},
			{"initials": "NEG", "score": -1},
			{"initials": "OLD", "score": -1.25},
			{"initials": "DEC", "score": 1500.5},
			{"initials": "RNG", "score": 9007199254740992},
			{"initials": "INF", "score": 1e309},
			{"initials": "A1C", "score": 7500},
			"entrada inválida"
		],
		"2": [
			{"initials": "000", "score": 0.0},
			{"initials": "TWO", "score": 600.0}
		]
	}
}"""
const UNNAMED_RANKING := {
	"version": 1,
	"stage_rankings": {
		"1": [{"score": 200}, {"initials": "ABC", "score": 100}],
		"4": [{"initials": "", "score": 900}, {"initials": "---", "score": 850},
			{"initials": "ACE", "score": 700, "entry_id": "keep", "slot_id": 2, "date": "2026-12-07"},
			{"initials": "A1B", "score": 700}, {"initials": "007", "score": 500}],
		"5": [{"initials": "---", "score": 1000}, {"initials": "TOP", "score": 1750}],
	},
}

var _failures := 0


func _ready() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	var expected_dir := OS.get_environment("DAYDREAM_RANKING_TEST_USER_DIR")
	if expected_dir.is_empty() or expected_dir.replace("\\", "/") != OS.get_user_data_dir():
		printerr("user:// precisa apontar para o diretório isolado do teste.")
		get_tree().quit(2)
		return
	var modes := ["write", "quit-unconfirmed", "phase-five-write", "read", "prepare-mixed", "mixed", "read-repaired",
		"prepare-legacy", "read-migrated", "prepare-unnamed", "read-cleaned"]
	if args.size() != 1 or args[0] not in modes:
		printerr("Informe um modo de teste válido.")
		get_tree().quit(2)
		return
	if (args[0] == "write" or args[0].begins_with("prepare-")) and FileAccess.file_exists(RANKING_PATH):
		printerr("Use um diretório de teste novo para gravar o ranking.")
		get_tree().quit(2)
		return
	match args[0]:
		"write":
			await _verify_write()
		"quit-unconfirmed":
			var snapshot := FileAccess.get_file_as_string(RANKING_PATH)
			SaveManager.on_stage_completed(5, 1000)
			var results := _show_results(Leaderboard.Run.new("level_5", 1000), 5)
			await _type("TOP")
			_check(results.get_node("%Initials").text == "TOP" and not results.get_node("%Save").disabled,
				"nickname preenchido ao fechar o jogo")
			_check(FileAccess.get_file_as_string(RANKING_PATH) == snapshot, "fechar sem confirmar mantém o JSON")
		"phase-five-write":
			_check(SaveManager.get_ranking(5).is_empty(), "fechar com nickname preenchido não salva a fase 5")
			SaveManager.on_stage_completed(5, 1750)
			var results := _show_results(Leaderboard.Run.new("level_5", 1750), 5)
			await _type("TOP")
			results.get_node("%Save").pressed.emit()
			_check(results.get_node("%Status").text == "Resultado salvo!", "a segunda partida com TOP foi salva")
		"read":
			_verify_read()
			await _verify_global_menu()
		"prepare-mixed":
			_write_fixture(RANKING_PATH, MIXED_JSON)
			_write_fixture(RANKING_PATH + ".corrupt", "backup anterior")
			_write_fixture(RANKING_PATH + ".bak", "backup de gravação anterior")
		"mixed":
			await _verify_mixed()
		"read-repaired":
			_verify_repaired()
		"prepare-legacy":
			var legacy := ConfigFile.new()
			legacy.set_value("leaderboard", "entries", [
				{"initials": "OLD", "score": 480}, {"initials": "BAD", "score": 10.5},
				{"initials": "---", "score": 500}, {"initials": "", "score": 490},
				{"score": 410}, {"initials": "007", "score": 400},
			])
			_check(legacy.save(LEGACY_PATH) == OK, "preparo do ranking legado")
		"read-migrated":
			_check(SaveManager.get_ranking_load_error() == OK, "leitura do ranking migrado")
			var migrated := SaveManager.get_ranking(4)
			_check(migrated.size() == 2 and migrated[0].initials == "OLD" and migrated[0].score is int
				and migrated[0].score == 480 and int(migrated[0].slot_id) == 0 and migrated[0].date.is_empty(),
				"migração preserva a pontuação válida e descarta placeholders e pontuação fracionária")
			_check(migrated.size() == 2 and migrated[1].initials == "007", "migração preserva zeros à esquerda")
			_check(FileAccess.file_exists(RANKING_PATH) and FileAccess.file_exists(LEGACY_PATH + ".migrated"),
				"migração grava o JSON e preserva o arquivo legado")
		"prepare-unnamed":
			_write_fixture(RANKING_PATH, JSON.stringify(UNNAMED_RANKING))
		"read-cleaned":
			_verify_cleaned()
	print("LEADERBOARD: %d falhas (%s)" % [_failures, args[0]])
	get_tree().quit(1 if _failures else 0)


func _verify_write() -> void:
	SaveManager.on_stage_completed(5, 1000)
	_check(SaveManager.get_ranking(5).is_empty() and not FileAccess.file_exists(RANKING_PATH),
		"concluir uma fase sem nickname não cria arquivo nem registro")
	var first := Leaderboard.Run.new(PHASE, 700)
	_check(first.load_error == OK and first.position == 1 and first.is_record, "ranking vazio")
	for invalid in ["", "AB", "A BC", "ÁBC", "A_B", "ABCD", "A!C", "---", "１２３"]:
		_check(first.register(invalid) == ERR_INVALID_PARAMETER, "nickname inválido: %s" % invalid)
	_check(first.register("ACE") == OK, "primeiro registro")
	_check(first.register("ACE") == ERR_ALREADY_EXISTS, "uma gravação por partida")
	for score: int in [500, 600, 800]:
		var run := Leaderboard.Run.new(PHASE, score)
		_check(run.register("ACE") == OK, "iniciais iguais em partidas distintas")
	var same_score := Leaderboard.Run.new(PHASE, 700)
	_check(same_score.position == 3 and same_score.register("TWO") == OK, "empate mantém a ordem de registro")
	_check(Leaderboard.Run.new(PHASE, 500).register("TIE") == ERR_UNAVAILABLE, "empate na quinta preserva o registro anterior")
	_check(Leaderboard.Run.new(PHASE, 499).register("LOW") == ERR_UNAVAILABLE, "pontuação insuficiente")
	var fifth := Leaderboard.Run.new(PHASE, 650)
	_check(fifth.position == 4 and not fifth.is_record and fifth.register("NEW") == OK, "substituição do quinto")
	var initial_file := FileAccess.get_file_as_string(RANKING_PATH)
	for scenario: Array in [[1300, "", "%Replay", 1], [660, "A1", "%Continue", 4], [1300, "ABC", "%Continue", 1]]:
		var abandoned := Leaderboard.Run.new(PHASE, scenario[0])
		SaveManager.on_stage_completed(4, abandoned.score)
		var display := _show_results(abandoned, 4)
		var entry: LineEdit = display.get_node("%Initials")
		var save: Button = display.get_node("%Save")
		await _type(scenario[1])
		_check(display.get_node("%Record").visible == (scenario[3] == 1)
			and abandoned.position == scenario[3], "prévia da classificação sem gravação")
		_check(save.disabled == (entry.text.length() < 3) and entry.text == scenario[1],
			"confirmação conforme a validade do campo")
		if save.disabled:
			entry.text_submitted.emit(entry.text)
			save.pressed.emit()
		var left: Array[bool] = []
		var request: Signal = display.replay_requested if scenario[2] == "%Replay" else display.continue_requested
		request.connect(func() -> void: left.append(true))
		display.get_node(scenario[2]).pressed.emit()
		save.pressed.emit()
		display.queue_free()
		await get_tree().process_frame
		_check(left.size() == 1 and not abandoned.saved and SaveManager.get_ranking(4) == fifth.entries
			and FileAccess.get_file_as_string(RANKING_PATH) == initial_file,
			"abandono preserva o Top 5 completo e o arquivo")

	_check(SaveManager.select_slot(2), "seleção do slot 2")
	SaveManager.on_stage_completed(4, 1200)
	_check(FileAccess.get_file_as_string(RANKING_PATH) == initial_file, "salvar progresso não grava ranking")
	var record := Leaderboard.Run.new(PHASE, 1200)
	_check(record.is_record and record.position == 1, "novo recorde")
	var results := _show_results(record, 4)
	var initials: LineEdit = results.get_node("%Initials")
	_check(initials.has_focus() and results.get_node("%Save").disabled, "foco visual e confirmação inicialmente bloqueada")
	await _type(" !ñw1iN9")
	_check(initials.text == "W1I" and not results.get_node("%Save").disabled and not record.saved,
		"teclado converte minúsculas, aceita dígitos, filtra inválidos e limita a três caracteres")
	_check(results.get_node("%Status").text != "Resultado salvo!", "prévia não indica gravação")
	results.get_node("%Save").pressed.emit()
	results.get_node("%Save").pressed.emit()
	_check(record.saved and record.entries[0].initials == "W1I"
		and results.get_node("%Status").text == "Resultado salvo!", "interface confirma só após gravar")
	var row: PanelContainer = results.get_node("%Rows/Row1")
	_check(row.get_node("Columns/Initials").text == "W1I"
		and row.get_theme_stylebox("panel") == results.current_row_style, "atualização e destaque imediatos")
	results.queue_free()
	await get_tree().process_frame
	results = Results.instantiate()
	add_child(results)
	results.present(record, 4, "A volta para casa", true)
	_check(not results.get_node("%Entry").visible, "reabertura da mesma partida")
	var tied := Leaderboard.Run.new(PHASE, 650)
	_check(tied.position == 0 and tied.entries.map(func(row: Dictionary) -> int: return row.score)
		== [1200, 800, 700, 700, 650], "ordenação decrescente e corte em cinco")
	_check(tied.entries[2].initials == "ACE" and tied.entries[3].initials == "TWO", "ordem de registro persistida no empate")
	results.present(tied, 4, "A volta para casa", true)
	_check(not results.get_node("%Entry").visible and results.get_node("%Position").text == "FORA DO TOP 5",
		"resultado insuficiente exibido sem iniciais")
	results.queue_free()
	await get_tree().process_frame

	_check(SaveManager.get_ranking(3).is_empty(), "ranking independente por fase")
	var nicknames := ["ABC", "A1B", "007", "000", "123"]
	for index in nicknames.size():
		var numeric := Leaderboard.Run.new("level_1", 1000 - index)
		_check(numeric.register(nicknames[index]) == OK, "registra %s" % nicknames[index])
	_check(Leaderboard.Run.new("level_2", 100).register("a1b") == OK
		and SaveManager.get_ranking(2)[0].initials == "A1B", "normaliza minúsculas também ao gravar")
	for placeholder in ["", "---"]:
		_check(SaveManager.replace_ranking(3, [{"initials": placeholder, "score": 100}]) == ERR_INVALID_DATA,
			"persistência rejeita nickname placeholder")
	_check(FileAccess.file_exists(RANKING_PATH), "ranking gravado no JSON")
	await _verify_global_menu()


func _show_results(run: Leaderboard.Run, stage: int) -> CanvasLayer:
	var results := Results.instantiate()
	add_child(results)
	results.present(run, stage, "Teste", true)
	return results


func _type(value: String) -> void:
	for character in value:
		var key := InputEventKey.new()
		key.keycode = character.to_upper().unicode_at(0) as Key
		key.unicode = character.unicode_at(0)
		key.pressed = true
		get_tree().root.push_input(key)
		await get_tree().process_frame


func _verify_read() -> void:
	var run := Leaderboard.Run.new(PHASE, 650)
	_check(run.load_error == OK and run.position == 0, "JSON válido após reabrir o processo")
	_check(run.entries.map(func(row: Dictionary) -> Variant: return row.score)
		== [1200, 800, 700, 700, 650], "Top 5 após reabrir o processo")
	_check(run.entries.map(func(row: Dictionary) -> String: return row.initials)
		== ["W1I", "ACE", "ACE", "TWO", "NEW"], "iniciais e ordem dos empates após reabrir")
	if not run.entries.is_empty():
		_check(run.entries[0].score is int and int(run.entries[0].slot_id) == 2, "tipo da pontuação e slot de origem")
	_check(SaveManager.get_slot_data(2).current_stage == 5, "progresso persistido no slot 2")
	_check(SaveManager.get_ranking(1).map(func(row: Dictionary) -> Variant: return row.initials)
		== ["ABC", "A1B", "007", "000", "123"], "nicknames persistem como strings após reiniciar")
	var final_rows := SaveManager.get_ranking(5)
	_check(final_rows.size() == 1 and final_rows[0].initials == "TOP" and final_rows[0].score == 1750,
		"depois de reiniciar, a fase 5 contém apenas TOP com 1750 pontos")
	_check(not FileAccess.file_exists(RANKING_PATH + ".corrupt"), "JSON válido dispensa backup de corrupção")


func _verify_global_menu() -> void:
	var tree := get_tree()
	tree.current_scene = null
	var error := tree.change_scene_to_file("res://Scenes/Menus/menu_principal.tscn")
	_check(error == OK, "abre o menu principal")
	if error != OK:
		return
	await tree.scene_changed
	tree.current_scene.get_node("Extras").pressed.emit()
	await tree.scene_changed
	tree.current_scene.get_node("CenterContainer/Opcoes/Ranking").pressed.emit()
	await tree.scene_changed
	var first_stage := tree.current_scene.get_node("%Fase1")
	var fourth_stage := tree.current_scene.get_node("%Fase4")
	var first_place := fourth_stage.get_node("%Rows/Place1")
	var third_place := first_stage.get_node("%Rows/Place3")
	_check(first_place.get_node("%Nickname").text == "W1I"
		and first_place.get_node("%Score").text == "001200"
		and third_place.get_node("%Nickname").text == "007"
		and third_place.get_node("%Score").text == "000998",
		"Extras → Ranking Global exibe os nicknames e preserva zeros à esquerda")
	tree.unload_current_scene()
	tree.current_scene = self
	await tree.process_frame


func _verify_mixed() -> void:
	var valid_rows := SaveManager.get_ranking(1)
	_check(SaveManager.get_ranking_load_error() == ERR_FILE_CORRUPT, "entradas inválidas sinalizadas")
	_check(valid_rows.map(func(row: Dictionary) -> Variant: return row.score)
		== [9007199254740991, 7500, 1200, 1200], "somente pontuações inteiras dentro da faixa segura")
	_check(valid_rows.all(func(row: Dictionary) -> bool: return row.score is int), "pontuações normalizadas para int")
	_check(valid_rows.map(func(row: Dictionary) -> String: return row.initials)
		== ["BIG", "A1C", "ACE", "EXP"], "iniciais válidas e ordenação estável no JSON misto")
	_check(SaveManager.get_ranking(2).map(func(row: Dictionary) -> Variant: return row.score)
		== [600, 0], "pontuações inteiras com notação decimal, incluindo zero")

	var blocked_path := ProjectSettings.globalize_path(RANKING_PATH + ".corrupt.1")
	_check(DirAccess.make_dir_absolute(blocked_path) == OK, "bloqueia o destino da cópia")
	var run := Leaderboard.Run.new("level_3", 750)
	var results := _show_results(run, 3)
	await _type("NEW")
	results.get_node("%Save").pressed.emit()
	_check(not run.saved and results.get_node("%Status").text.begins_with("Não foi possível salvar."),
		"falha da cópia impede a gravação e a mensagem de sucesso")
	_check(SaveManager.get_ranking(3).is_empty(), "falha preserva também o ranking em memória")
	_check(SaveManager.get_ranking_load_error() == ERR_FILE_CORRUPT, "falha preserva o estado de corrupção")
	_check(FileAccess.get_file_as_string(RANKING_PATH) == MIXED_JSON, "falha mantém o JSON ativo intacto")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt") == "backup anterior", "falha preserva o backup anterior")
	_check(DirAccess.remove_absolute(blocked_path) == OK, "libera o destino da cópia")
	results.get_node("%Save").pressed.emit()
	_check(run.saved and results.get_node("%Status").text == "Resultado salvo!",
		"nova tentativa preserva o original e grava")
	_verify_repaired()


func _verify_repaired() -> void:
	_check(SaveManager.get_ranking_load_error() == OK, "ranking reparado sem erro")
	_check(SaveManager.get_ranking(1).map(func(row: Dictionary) -> Variant: return row.score)
		== [9007199254740991, 7500, 1200, 1200], "pontuações válidas preservadas ao regravar")
	var rows := SaveManager.get_ranking(3)
	_check(rows.size() == 1 and rows[0].initials == "NEW" and rows[0].score == 750, "nova pontuação registrada")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt") == "backup anterior", "cópia anterior preservada")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt.1") == MIXED_JSON, "nova cópia preserva o original")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".bak") == "backup de gravação anterior", "backup de gravação preservado")


func _verify_cleaned() -> void:
	var repaired: Dictionary = UNNAMED_RANKING.duplicate(true)
	for stage: String in repaired.stage_rankings:
		var rows: Array = repaired.stage_rankings[stage]
		repaired.stage_rankings[stage] = rows.filter(func(row: Dictionary) -> bool:
			return row.get("initials", "") not in ["", "---"])
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RANKING_PATH))
	for stage in range(1, 6):
		var expected: Array = repaired.stage_rankings.get(str(stage), [])
		var loaded := SaveManager.get_ranking(stage)
		for row: Dictionary in loaded:
			if row.has("slot_id"):
				row["slot_id"] = int(row["slot_id"])
		var expected_json: Array = JSON.parse_string(JSON.stringify(expected))
		_check(loaded == expected and on_disk.stage_rankings[str(stage)] == expected_json,
			"fase %d remove exclusivamente as entradas sem nickname e persiste a limpeza ao carregar" % stage)
	_check(SaveManager.get_ranking_load_error() == OK, "placeholders antigos são migrados na leitura")


func _write_fixture(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_check(file != null, "abre o arquivo de teste %s" % path)
	if file != null:
		file.store_string(contents)
		file.close()


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHA: ", description)
