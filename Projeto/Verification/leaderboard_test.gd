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
			{"initials": "", "score": 0.0},
			{"initials": "TWO", "score": 600.0}
		]
	}
}"""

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
	var modes := ["write", "read", "prepare-mixed", "mixed", "read-repaired", "prepare-legacy", "read-migrated"]
	if args.size() != 1 or args[0] not in modes:
		printerr("Informe um modo de teste válido.")
		get_tree().quit(2)
		return
	if args[0] in ["write", "prepare-mixed", "prepare-legacy"] and FileAccess.file_exists(RANKING_PATH):
		printerr("Use um diretório de teste novo para gravar o ranking.")
		get_tree().quit(2)
		return
	match args[0]:
		"write":
			await _verify_write()
		"read":
			_verify_read()
			await _verify_global_menu()
		"prepare-mixed":
			_write_fixture(RANKING_PATH, MIXED_JSON)
			_write_fixture(RANKING_PATH + ".corrupt", "backup anterior")
			_write_fixture(RANKING_PATH + ".bak", "backup de gravação anterior")
		"mixed":
			_verify_mixed()
		"read-repaired":
			_verify_repaired()
		"prepare-legacy":
			var legacy := ConfigFile.new()
			legacy.set_value("leaderboard", "entries", [
				{"initials": "OLD", "score": 480}, {"initials": "BAD", "score": 10.5},
			])
			_check(legacy.save(LEGACY_PATH) == OK, "preparo do ranking legado")
		"read-migrated":
			_check(SaveManager.get_ranking_load_error() == OK, "leitura do ranking migrado")
			var migrated := SaveManager.get_ranking(4)
			_check(migrated.size() == 1 and migrated[0].initials == "OLD" and migrated[0].score is int
				and migrated[0].score == 480 and int(migrated[0].slot_id) == 0 and migrated[0].date.is_empty(),
				"migração preserva o registro inteiro e rejeita a pontuação fracionária")
			_check(FileAccess.file_exists(RANKING_PATH) and FileAccess.file_exists(LEGACY_PATH + ".migrated"),
				"migração grava o JSON e preserva o arquivo legado")
	print("LEADERBOARD: %d falhas (%s)" % [_failures, args[0]])
	get_tree().quit(1 if _failures else 0)


func _verify_write() -> void:
	var first := Leaderboard.Run.new(PHASE, 700)
	_check(first.load_error == OK and first.position == 1 and first.is_record, "ranking vazio")
	_check(first.register("AB") == ERR_INVALID_PARAMETER and first.register("A1C") == ERR_INVALID_PARAMETER
		and first.register("ÁBC") == ERR_INVALID_PARAMETER, "iniciais inválidas")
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

	_check(SaveManager.select_slot(2), "seleção do slot 2")
	SaveManager.on_stage_completed(4, 1200)
	var pending_id := SaveManager.get_last_submission_entry_id(4, 1200)
	_check(not pending_id.is_empty(), "a conclusão da fase grava a entrada para receber as iniciais")
	var record := Leaderboard.Run.new(PHASE, 1200)
	_check(record.is_record and record.position == 1, "novo recorde")
	var results := Results.instantiate()
	add_child(results)
	results.present(record, 4, "A volta para casa", true)
	var initials: LineEdit = results.get_node("%Initials")
	_check(initials.has_focus() and results.get_node("%Save").disabled, "foco visual e confirmação inicialmente bloqueada")
	var letters := "w1iÑn"
	for letter in letters:
		var key := InputEventKey.new()
		key.keycode = letter.to_upper().unicode_at(0) as Key
		key.unicode = letter.unicode_at(0)
		key.pressed = true
		get_tree().root.push_input(key)
		await get_tree().process_frame
	_check(initials.text == "WIN" and not results.get_node("%Save").disabled and not record.saved, "digitação e normalização antes da confirmação")
	results.get_node("%Save").pressed.emit()
	results.get_node("%Save").pressed.emit()
	_check(record.saved and record.entries[0].initials == "WIN", "gravação na interface")
	var row: PanelContainer = results.get_node("%Rows/Row1")
	_check(row.get_node("Columns/Initials").text == "WIN"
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
	_check(FileAccess.file_exists(RANKING_PATH), "ranking gravado no JSON")
	await _verify_global_menu()


func _verify_read() -> void:
	var run := Leaderboard.Run.new(PHASE, 650)
	_check(run.load_error == OK and run.position == 0, "JSON válido após reabrir o processo")
	_check(run.entries.map(func(row: Dictionary) -> Variant: return row.score)
		== [1200, 800, 700, 700, 650], "Top 5 após reabrir o processo")
	_check(run.entries.map(func(row: Dictionary) -> String: return row.initials)
		== ["WIN", "ACE", "ACE", "TWO", "NEW"], "iniciais e ordem dos empates após reabrir")
	if not run.entries.is_empty():
		_check(run.entries[0].score is int and int(run.entries[0].slot_id) == 2, "tipo da pontuação e slot de origem")
	_check(SaveManager.get_slot_data(2).current_stage == 5, "progresso persistido no slot 2")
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
	var entries := tree.current_scene.get_node("CenterContainer/Panel/Content/Entries") as RichTextLabel
	_check("1. WIN  001200" in entries.text, "Extras → Ranking Global exibe WIN com 1200 pontos")
	tree.unload_current_scene()
	tree.current_scene = self
	await tree.process_frame


func _verify_mixed() -> void:
	var valid_rows := SaveManager.get_ranking(1)
	_check(SaveManager.get_ranking_load_error() == ERR_FILE_CORRUPT, "entradas inválidas sinalizadas")
	_check(valid_rows.map(func(row: Dictionary) -> Variant: return row.score)
		== [9007199254740991, 1200, 1200], "somente pontuações inteiras dentro da faixa segura")
	_check(valid_rows.all(func(row: Dictionary) -> bool: return row.score is int), "pontuações normalizadas para int")
	_check(valid_rows.map(func(row: Dictionary) -> String: return row.initials)
		== ["BIG", "ACE", "EXP"], "iniciais válidas e ordenação estável no JSON misto")
	_check(SaveManager.get_ranking(2).map(func(row: Dictionary) -> Variant: return row.score)
		== [600, 0], "pontuações inteiras com notação decimal, incluindo zero")

	var blocked_path := ProjectSettings.globalize_path(RANKING_PATH + ".corrupt.1")
	_check(DirAccess.make_dir_absolute(blocked_path) == OK, "bloqueia o destino da cópia")
	_check(SaveManager.replace_ranking(3, [{"initials": "NEW", "score": 750}]) != OK, "falha da cópia impede a gravação")
	_check(SaveManager.get_ranking(3).is_empty(), "falha preserva também o ranking em memória")
	_check(SaveManager.get_ranking_load_error() == ERR_FILE_CORRUPT, "falha preserva o estado de corrupção")
	_check(FileAccess.get_file_as_string(RANKING_PATH) == MIXED_JSON, "falha mantém o JSON ativo intacto")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt") == "backup anterior", "falha preserva o backup anterior")
	_check(DirAccess.remove_absolute(blocked_path) == OK, "libera o destino da cópia")
	_check(SaveManager.replace_ranking(3, [{"initials": "NEW", "score": 750}]) == OK, "nova tentativa preserva o original e grava")
	_verify_repaired()


func _verify_repaired() -> void:
	_check(SaveManager.get_ranking_load_error() == OK, "ranking reparado sem erro")
	_check(SaveManager.get_ranking(1).map(func(row: Dictionary) -> Variant: return row.score)
		== [9007199254740991, 1200, 1200], "pontuações válidas preservadas ao regravar")
	_check(SaveManager.get_ranking(3) == [{"initials": "NEW", "score": 750}], "nova pontuação registrada")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt") == "backup anterior", "cópia anterior preservada")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".corrupt.1") == MIXED_JSON, "nova cópia preserva o original")
	_check(FileAccess.get_file_as_string(RANKING_PATH + ".bak") == "backup de gravação anterior", "backup de gravação preservado")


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
