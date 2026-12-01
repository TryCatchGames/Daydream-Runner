extends SceneTree
## Execute com --headless --fixed-fps 60 --script res://Verification/leaderboard_test.gd.
## Use "-- <id> write" e depois "-- <id> read" para verificar entre processos.
## O ID identifica arquivos de teste separados do ranking da fase 4.

const Leaderboard := preload("res://Scripts/leaderboard.gd")
const Results := preload("res://Scenes/Menus/leaderboard_results.tscn")

class FailingStorage extends "res://Scripts/leaderboard_storage.gd":
	func save_scores(_entries: Array, _damaged: bool) -> Error:
		return ERR_CANT_CREATE

var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_valid_identifier() or args[1] not in ["write", "read"]:
		printerr("Informe um ID novo e o modo write ou read.")
		quit(2)
		return
	var phase := "test_%s" % args[0]
	var run := Leaderboard.Run.new(phase, 650 if args[1] == "read" else 700)
	if args[1] == "read":
		_check(run.load_error == OK and run.position == 0 and run.entries.size() == 5, "Top 5 após reabrir o processo")
		if run.entries.size() == 5:
			_check(run.entries[0].initials == "WIN" and run.entries[4].initials == "NEW", "registros após reabrir")
	else:
		if not run.entries.is_empty():
			printerr("Use um ID de teste novo para escrever.")
			quit(2)
			return
		await _verify_write(phase, run)
	print("LEADERBOARD: %d falhas (%s)" % [_failures, args[1]])
	quit(1 if _failures else 0)


func _verify_write(phase: String, first: Leaderboard.Run) -> void:
	_check(first.load_error == OK and first.position == 1 and first.is_record, "ranking vazio")
	_check(first.register("AB") == ERR_INVALID_PARAMETER and first.register("A1C") == ERR_INVALID_PARAMETER
		and first.register("ÁBC") == ERR_INVALID_PARAMETER, "iniciais inválidas")
	_check(first.register("ACE") == OK, "primeiro registro")
	_check(first.register("ACE") == ERR_ALREADY_EXISTS, "uma gravação por partida")
	for score: int in [500, 600, 800]:
		var run := Leaderboard.Run.new(phase, score)
		_check(run.register("ACE") == OK, "iniciais iguais em partidas distintas")
	var same_score := Leaderboard.Run.new(phase, 700)
	_check(same_score.position == 3 and same_score.register("TWO") == OK, "empate mantém a ordem de registro")
	_check(Leaderboard.Run.new(phase, 500).register("TIE") == ERR_UNAVAILABLE, "empate na quinta preserva o registro anterior")
	_check(Leaderboard.Run.new(phase, 499).register("LOW") == ERR_UNAVAILABLE, "pontuação insuficiente")
	var fifth := Leaderboard.Run.new(phase, 650)
	_check(fifth.position == 4 and not fifth.is_record and fifth.register("NEW") == OK, "substituição do quinto")

	var record := Leaderboard.Run.new(phase, 900)
	_check(record.is_record and record.position == 1, "novo recorde")
	var results := Results.instantiate()
	root.add_child(results)
	results.present(record, 4, "A volta para casa", true)
	var initials: LineEdit = results.get_node("%Initials")
	_check(initials.has_focus() and results.get_node("%Save").disabled, "foco visual e confirmação inicialmente bloqueada")
	var letters := "w1iÑn"
	for letter in letters:
		var key := InputEventKey.new()
		key.keycode = letter.to_upper().unicode_at(0) as Key
		key.unicode = letter.unicode_at(0)
		key.pressed = true
		root.push_input(key)
		await process_frame
	_check(initials.text == "WIN" and not results.get_node("%Save").disabled and not record.saved, "digitação e normalização antes da confirmação")
	results.get_node("%Save").pressed.emit()
	results.get_node("%Save").pressed.emit()
	_check(record.saved and record.entries[0].initials == "WIN", "gravação na interface")
	var row: PanelContainer = results.get_node("%Rows/Row1")
	_check(row.get_node("Columns/Initials").text == "WIN"
		and row.get_theme_stylebox("panel") == results.current_row_style, "atualização e destaque imediatos")
	results.queue_free()
	await process_frame
	results = Results.instantiate()
	root.add_child(results)
	results.present(record, 4, "A volta para casa", true)
	_check(not results.get_node("%Entry").visible, "reabertura da mesma partida")
	var tied := Leaderboard.Run.new(phase, 650)
	_check(tied.position == 0 and tied.entries.map(func(row: Dictionary) -> int: return row.score)
		== [900, 800, 700, 700, 650], "ordenação decrescente e corte em cinco")
	_check(tied.entries[2].initials == "ACE" and tied.entries[3].initials == "TWO", "ordem de registro persistida no empate")
	results.present(tied, 4, "A volta para casa", true)
	_check(not results.get_node("%Entry").visible and results.get_node("%Position").text == "FORA DO TOP 5",
		"resultado insuficiente exibido sem iniciais")
	results.queue_free()
	await process_frame

	var other := phase + "_other"
	var other_path := "user://high_scores_%s.cfg" % other
	_check(Leaderboard.Run.new(other, 100).entries.is_empty(), "ranking independente por fase")
	var config := ConfigFile.new()
	config.set_value("leaderboard", "entries", [{"initials": "ACE", "score": 480}, {"initials": "?", "score": 10}])
	_check(config.save(other_path) == OK, "preparo de arquivo parcialmente inválido")
	var damaged := Leaderboard.Run.new(other, 300)
	_check(damaged.load_error != OK and damaged.entries.size() == 1 and damaged.position == 2,
		"recuperação de registro válido")
	_check(damaged.register("FIX") == OK and Leaderboard.Run.new(other, 0).load_error == OK, "recuperação do arquivo")
	var backups := DirAccess.get_files_at("user://")
	_check(Array(backups).any(func(file: String) -> bool: return file.begins_with(other_path.get_file()) and file.ends_with(".corrupt")),
		"backup da versão inválida")
	var broken_file := FileAccess.open(other_path, FileAccess.WRITE)
	broken_file.store_string("[leaderboard]\nentries=[?")
	broken_file.close()
	var unreadable := Leaderboard.Run.new(other, 220)
	_check(unreadable.load_error != OK and unreadable.position == 1 and unreadable.register("FIX") == OK,
		"recuperação após arquivo ilegível")
	var failure := Leaderboard.Run.new(phase, 950)
	failure._storage = FailingStorage.new(phase)
	results = Results.instantiate()
	root.add_child(results)
	results.present(failure, 4, "A volta para casa", true)
	results.get_node("%Initials").text = "ERR"
	results.get_node("%Initials").text_changed.emit("ERR")
	results.get_node("%Save").pressed.emit()
	_check(not failure.saved and results.get_node("%Status").text.begins_with("Não foi possível salvar"),
		"falha de gravação informada")
	var left: Array[int] = []
	results.continue_requested.connect(func() -> void: left.append(1))
	results.get_node("%Continue").pressed.emit()
	_check(left.size() == 1, "permite continuar após falha")
	results.queue_free()
	await process_frame


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHA: ", description)
