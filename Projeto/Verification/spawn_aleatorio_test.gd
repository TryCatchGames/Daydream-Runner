extends SceneTree

const Trecho := preload("res://Scripts/trecho_volta.gd")
const LEVEL_1 := preload("res://Scenes/Fases/Level_1.tscn")
const LEVEL_2 := preload("res://Scenes/Fases/Level_2.tscn")
const LEVEL_4 := preload("res://Scenes/Fases/Level_4.tscn")

var falhas := 0


func _initialize() -> void:
	testar.call_deferred()


func conferir(ok: bool, mensagem: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA: ", mensagem)


func testar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var a := PackedScene.new()
	var b := PackedScene.new()
	conferir(Trecho.sortear_cena([], rng) == null, "lista vazia")
	conferir(Trecho.sortear_cena([null, null], rng) == null, "lista só com nulos")
	conferir(Trecho.sortear_cena([a], rng) == a, "lista unitária")
	conferir(Trecho.sortear_cena([null, a, null], rng) == a, "única entrada válida")
	var lista: Array[PackedScene] = [a, null, b, a]
	var total_a := 0
	var anterior: PackedScene
	var repetiu := false
	for i in 6000:
		var cena := Trecho.sortear_cena(lista, rng)
		conferir(cena == a or cena == b, "somente entradas válidas da lista")
		total_a += int(cena == a)
		repetiu = repetiu or cena == anterior
		anterior = cena
	conferir(repetiu, "repetição consecutiva")
	conferir(absi(total_a - 4000) < 200, "variedade e peso 2:1 com semente fixa")
	conferir(lista == [a, null, b, a], "lista original preservada")

	var fase = LEVEL_4.instantiate()
	fase.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(fase)
	fase.rng.seed = 42
	var rng_esperado := RandomNumberGenerator.new()
	rng_esperado.seed = 42
	fase.em_batalha = true
	fase.player.position.x = 100
	for trecho in fase.trechos:
		fase.trecho = trecho.duplicate()
		fase.trecho.limite = 3
		fase.inimigo = 0
		fase.coleta = 0
		var rodadas: int = fase.trecho.limite
		for i in rodadas:
			fase._repor_inimigo()
			if not trecho.inimigos.is_empty():
				var inimigo: Node2D = fase.inimigos.get_child(i)
				var sorteado: PackedScene = trecho.inimigos[rng_esperado.randi_range(0, trecho.inimigos.size() - 1)]
				conferir(inimigo.scene_file_path == sorteado.resource_path, "inimigo sorteado do trecho")
				var altura: float = fase.ALTURAS_INIMIGOS[i]
				if inimigo.has_method("is_ground_enemy") and inimigo.call("is_ground_enemy"):
					altura = fase.player.global_position.y
				conferir(inimigo.position == Vector2(1340 if i % 2 == 0 else -65, altura),
					"lado e altura do inimigo")
			fase._criar_coleta()
			var item: Area2D = fase.coletas.get_child(i)
			var coleta_sorteada: PackedScene = trecho.coletas[rng_esperado.randi_range(0, trecho.coletas.size() - 1)]
			conferir(item.scene_file_path == coleta_sorteada.resource_path, "coleta sorteada do trecho")
			conferir(item.position == fase.PONTOS_COLETA[i], "alternância dos pontos de coleta")
			if i > 0:
				conferir(fase.coletas.get_child(i - 1).is_queued_for_deletion(), "substituição da coleta")
		conferir(fase.ate_inimigo == trecho.reposicao and fase.ate_coleta == trecho.intervalo_coleta,
			"intervalos do trecho")
		conferir(fase.inimigos.get_child_count() == (0 if trecho.inimigos.is_empty() else rodadas),
			"trecho sem inimigos respeitado")
		fase.restante = 30.0
		var quantidade: int = fase.inimigos.get_child_count()
		fase._physics_process(1.0 / 60.0)
		conferir(fase.inimigos.get_child_count() == quantidade, "intervalo impede reposição imediata")
		fase.ate_inimigo = 0.0
		fase._physics_process(1.0 / 60.0)
		conferir(fase.inimigos.get_child_count() == quantidade, "limite impede reposição")
		await process_frame
		for grupo: Node in [fase.inimigos, fase.coletas]:
			for filho in grupo.get_children():
				filho.free()
	fase.trecho = Trecho.new()
	fase.trecho.inimigos = [null] as Array[PackedScene]
	fase.trecho.coletas = [null] as Array[PackedScene]
	fase._repor_inimigo()
	fase._criar_coleta()
	conferir(fase.inimigos.get_child_count() == 0 and fase.coletas.get_child_count() == 0,
		"spawns ignoram listas só com nulos")
	conferir(fase.ate_inimigo > 0 and fase.ate_coleta > 0, "nova tentativa aguarda o intervalo")
	fase.free()

	var primeira = LEVEL_1.instantiate()
	primeira.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(primeira)
	primeira._rng.seed = 42
	rng_esperado.seed = 42
	primeira._trecho_atual = primeira.semaforo_1
	var inimigos_primeiro: Array[PackedScene] = primeira.semaforo_1.inimigos
	var coletas_primeiro: Array[PackedScene] = primeira.semaforo_1.coletas
	for i in 6:
		primeira._repor_inimigo()
		var inimigo_sorteado := inimigos_primeiro[rng_esperado.randi_range(0, inimigos_primeiro.size() - 1)]
		conferir(primeira.inimigos.get_child(i).scene_file_path == inimigo_sorteado.resource_path,
			"Fase 1 sorteia o inimigo do primeiro semáforo")
		primeira._criar_coleta_batalha()
		var coleta_sorteada := coletas_primeiro[rng_esperado.randi_range(0, coletas_primeiro.size() - 1)]
		conferir(primeira.coletas.get_child(i).scene_file_path == coleta_sorteada.resource_path,
			"Fase 1 sorteia o power-up do primeiro semáforo")
	var total_inimigos: int = primeira.inimigos.get_child_count()
	var total_coletas: int = primeira.coletas.get_child_count()
	primeira._trecho_atual = Trecho.new()
	primeira._trecho_atual.inimigos = [null] as Array[PackedScene]
	primeira._trecho_atual.coletas = [null, primeira.power_ups_corrida.front()] as Array[PackedScene]
	primeira._repor_inimigo()
	primeira._criar_coleta_batalha()
	conferir(primeira.inimigos.get_child_count() == total_inimigos and primeira._ate_inimigo > 0,
		"Fase 1 aguarda intervalo sem inimigo válido")
	conferir(primeira.coletas.get_child(total_coletas).scene_file_path == primeira.power_ups_corrida.front().resource_path,
		"Fase 1 sorteia a coleta válida da batalha")
	primeira.free()

	for cena_fase in [LEVEL_1, LEVEL_2]:
		var corrida = cena_fase.instantiate()
		corrida.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(corrida)
		var fase_1: bool = cena_fase == LEVEL_1
		var propriedade := "power_ups_corrida" if fase_1 else "power_ups_de_corrida"
		var metodo := "_criar_coleta_corrida" if fase_1 else "_criar_coleta_de_corrida"
		var cena_valida: PackedScene = corrida.get(propriedade).front()
		corrida.set(propriedade, [null] as Array[PackedScene])
		corrida.call(metodo)
		conferir(corrida.coletas.get_child_count() == 0, "corrida ignora lista só com nulos")
		corrida.set(propriedade, [null, cena_valida] as Array[PackedScene])
		corrida.call(metodo)
		conferir(corrida.coletas.get_child(0).scene_file_path == cena_valida.resource_path,
			"corrida usa a única coleta válida")
		corrida.free()
	print("SPAWN_ALEATORIO: %d falhas" % falhas)
	quit(int(falhas > 0))
