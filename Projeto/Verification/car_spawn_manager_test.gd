extends SceneTree

const GERENCIADOR := preload("res://Scenes/Spawners/CarSpawnManager.tscn")
const GERENCIADOR_SCRIPT := preload("res://Scripts/car_spawn_manager.gd")
const FASE_2 := preload("res://Scenes/Fases/Level_2.tscn")
const FASE_4 := preload("res://Scenes/Fases/Level_4.tscn")
const POSTE_CAIDO := preload("res://Scenes/Outros/poste_caido.tscn")
const CARROS: Array[PackedScene] = [
	preload("res://Scenes/Carros/carro_azul.tscn"),
	preload("res://Scenes/Carros/carro_branco.tscn"),
	preload("res://Scenes/Carros/carro_preto.tscn"),
	preload("res://Scenes/Carros/carro_vermelho.tscn"),
	preload("res://Scenes/Carros/carro_jipe_verde.tscn"),
	preload("res://Scenes/Carros/carroShiny.tscn"),
]

var falhas := 0


func _initialize() -> void:
	testar.call_deferred()


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)


func testar() -> void:
	testar_probabilidades()
	testar_spawn_unico_e_espacamento()
	await testar_intervalo_e_integracao()
	print("CAR_SPAWN_MANAGER: ", falhas, " falhas")
	quit(1 if falhas else 0)


func testar_probabilidades() -> void:
	var gerenciador := GERENCIADOR.instantiate() as GERENCIADOR_SCRIPT
	gerenciador.auto_start = false
	root.add_child(gerenciador)
	gerenciador.rng.seed = 742109
	conferir(is_equal_approx(gerenciador.minimum_sequence_interval, 2.6)
			and is_equal_approx(gerenciador.maximum_sequence_interval, 4.0), "intervalo mínimo e máximo vêm configurados e podem ser editados no Inspector")
	conferir(is_equal_approx(gerenciador.initial_additional_car_chance_percent, 25.0)
			and is_equal_approx(gerenciador.chance_reduction_percent, 50.0), "chance inicial e redução ficam expostas no Inspector")
	conferir(is_equal_approx(gerenciador.distance_between_cars, 10.0)
			and is_equal_approx(gerenciador.shiny_car_chance_percent, 5.0), "distância e chance Shiny vêm configuradas no Inspector")
	conferir(gerenciador.available_car_scenes.size() == 6 and gerenciador.shiny_car_scene == CARROS[5],
			"a lista configurável contém as seis cenas existentes e identifica o Shiny")
	conferir(is_equal_approx(gerenciador._next_additional_chance_percent(25.0), 12.5), "chance do terceiro carro cai para 12,5%")
	conferir(is_equal_approx(gerenciador._next_additional_chance_percent(12.5), 6.25), "chance do quarto carro cai para 6,25%")
	conferir(is_equal_approx(gerenciador._next_additional_chance_percent(6.25), 3.125), "chance do quinto carro cai para 3,125%")

	const TENTATIVAS := 100000
	var com_segundo := 0
	var com_terceiro := 0
	var com_quarto := 0
	for _i in TENTATIVAS:
		var quantidade := gerenciador._roll_sequence_car_count()
		if quantidade >= 2:
			com_segundo += 1
		if quantidade >= 3:
			com_terceiro += 1
		if quantidade >= 4:
			com_quarto += 1
	conferir(absf(float(com_segundo) / TENTATIVAS - 0.25) < 0.01, "segundo carro aparece com probabilidade aproximada de 25%")
	conferir(absf(float(com_terceiro) / maxf(com_segundo, 1) - 0.125) < 0.015, "terceiro carro aparece com 12,5% condicionado ao segundo")
	conferir(absf(float(com_quarto) / maxf(com_terceiro, 1) - 0.0625) < 0.025, "quarto carro aparece com 6,25% condicionado ao terceiro")

	gerenciador.rng.seed = 285073
	var contagens := [0, 0, 0, 0, 0, 0]
	for _i in TENTATIVAS:
		var selecionado: PackedScene = gerenciador._choose_car_scene()
		var indice := CARROS.find(selecionado)
		if indice >= 0:
			contagens[indice] += 1
	conferir(absf(float(contagens[5]) / TENTATIVAS - 0.05) < 0.005, "carro Shiny selecionado em aproximadamente 5% das escolhas")
	for indice in range(5):
		conferir(absf(float(contagens[indice]) / TENTATIVAS - 0.19) < 0.006, "carro regular divide igualmente a probabilidade restante")
	gerenciador.free()


func testar_spawn_unico_e_espacamento() -> void:
	var container := Node2D.new()
	root.add_child(container)
	var gerenciador := GERENCIADOR.instantiate() as GERENCIADOR_SCRIPT
	gerenciador.auto_start = false
	gerenciador.available_car_scenes.clear()
	gerenciador.available_car_scenes.append(CARROS[0])
	gerenciador.initial_additional_car_chance_percent = 0.0
	container.add_child(gerenciador)
	var jipe := CARROS[4].instantiate() as Node2D
	var bordas_jipe: Vector2 = gerenciador._get_horizontal_collision_bounds(jipe)
	conferir(bordas_jipe.is_equal_approx(Vector2(-130.0, 241.0)), "a largura do jipe inclui o offset de sua colisão")
	jipe.free()
	conferir(gerenciador._spawn_sequence() == 1, "chance adicional zero gera somente o primeiro carro")
	var primeiro := _carros_em(container)
	conferir(primeiro.size() == 1, "spawn individual cria exatamente um veículo")
	_limpar_carros(container)

	gerenciador.initial_additional_car_chance_percent = 100.0
	gerenciador.chance_reduction_percent = 0.0
	gerenciador.distance_between_cars = 10.0
	conferir(gerenciador._spawn_sequence() == 2, "chance inicial garantida produz um par, sem tentativa adicional")
	var par := _carros_em(container)
	conferir(par.size() == 2, "a sequência de teste contém dois veículos")
	if par.size() == 2:
		var bordas_1: Vector2 = gerenciador._get_horizontal_collision_bounds(par[0])
		var bordas_2: Vector2 = gerenciador._get_horizontal_collision_bounds(par[1])
		var gap := par[1].position.x + bordas_2.x - (par[0].position.x + bordas_1.y)
		conferir(par[1].position.x > par[0].position.x, "carro adicional nasce atrás do anterior")
		conferir(absf(gap - 10.0) < 0.01, "as bordas reais das colisões preservam 10 px de distância")
	_limpar_carros(container)
	container.queue_free()
	await process_frame


func testar_intervalo_e_integracao() -> void:
	var container := Node2D.new()
	root.add_child(container)
	var gerenciador := GERENCIADOR.instantiate() as GERENCIADOR_SCRIPT
	gerenciador.auto_start = false
	gerenciador.initial_spawn_delay = 0.0
	gerenciador.minimum_sequence_interval = 0.2
	gerenciador.maximum_sequence_interval = 0.2
	gerenciador.initial_additional_car_chance_percent = 0.0
	gerenciador.available_car_scenes.clear()
	gerenciador.available_car_scenes.append(CARROS[0])
	container.add_child(gerenciador)
	var starts: Array[int] = []
	var finishes: Array[int] = []
	var timer_stopped_on_finish: Array[bool] = []
	gerenciador.sequence_started.connect(func(_indice: int) -> void: starts.append(Time.get_ticks_msec()))
	gerenciador.sequence_finished.connect(func(_indice: int, _quantidade: int) -> void:
		finishes.append(Time.get_ticks_msec())
		timer_stopped_on_finish.append(gerenciador._sequence_timer.is_stopped())
	)
	conferir(gerenciador.get_child_count() == 1 and gerenciador.get_node("SequenceTimer") is Timer,
			"o gerenciador usa somente um Timer para as sequências")
	await process_frame
	gerenciador.start_spawning()
	gerenciador.start_spawning()
	var limite := Time.get_ticks_msec() + 1500
	while starts.size() < 3 and Time.get_ticks_msec() < limite:
		await process_frame
	conferir(starts.size() == 3 and finishes.size() == 3, "o temporizador único inicia três sequências completas")
	conferir(timer_stopped_on_finish.size() == 3 and timer_stopped_on_finish.all(func(parado: bool) -> bool: return parado),
			"o próximo intervalo é programado somente após o término de cada sequência")
	if starts.size() >= 3 and finishes.size() >= 2:
		conferir(starts[2] - finishes[1] >= 160, "intervalo começa depois do término da segunda sequência")
	var count_before_stop := starts.size()
	gerenciador.stop_spawning()
	await create_timer(0.18).timeout
	conferir(starts.size() == count_before_stop, "stop_spawning cancela as próximas sequências")
	container.queue_free()
	await process_frame

	var fase := FASE_2.instantiate()
	var spawner_fase := fase.get_node("CarSpawnManager") as GERENCIADOR_SCRIPT
	conferir(spawner_fase.auto_start and is_equal_approx(spawner_fase.initial_spawn_delay, 2.0),
			"a Fase 2 inicia o gerenciador após o atraso inicial configurado")
	spawner_fase.auto_start = false
	(fase.get_node("Musica") as AudioStreamPlayer).autoplay = false
	root.add_child(fase)
	conferir(spawner_fase._resolve_spawn_container() == fase.get_node("Trafego"), "Fase 2 direciona carros ao contêiner de tráfego existente")
	conferir(spawner_fase.available_car_scenes.size() == 6, "as seis cenas de carro existentes estão disponíveis no Inspector")
	var script_gerenciador_fase_2: Script = spawner_fase.get_script()
	spawner_fase.initial_additional_car_chance_percent = 0.0
	conferir(spawner_fase._spawn_sequence() == 1, "gerenciador integrado pode gerar um carro na Fase 2")
	var carros_fase := _carros_em(fase.get_node("Trafego"))
	conferir(carros_fase.size() == 1 and is_equal_approx(carros_fase[0].position.y, 497.0), "carro integrado conserva a altura de spawn da Fase 2")
	var quantidade_obstaculos := 0
	for cena in fase.obstaculos:
		if cena != null:
			quantidade_obstaculos += 1
	conferir(quantidade_obstaculos == 3, "a lista legada mantém somente os três postes previstos")
	fase.queue_free()
	await process_frame

	var fase_4 := FASE_4.instantiate()
	var spawner_fase_4 := fase_4.get_node("CarSpawnManager") as GERENCIADOR_SCRIPT
	(fase_4.get_node("Musica") as AudioStreamPlayer).autoplay = false
	root.add_child(fase_4)
	conferir(spawner_fase_4.get_script() == script_gerenciador_fase_2,
			"Fases 2 e 4 usam o mesmo script do gerenciador")
	conferir(spawner_fase_4.scene_file_path == GERENCIADOR.resource_path,
			"Fases 2 e 4 instanciam a mesma cena do gerenciador")
	conferir(spawner_fase_4.available_car_scenes.size() == 6,
			"Fase 4 mantém as mesmas seis cenas de carros disponíveis")
	conferir(is_equal_approx(spawner_fase_4.minimum_sequence_interval, 2.6)
			and is_equal_approx(spawner_fase_4.maximum_sequence_interval, 4.0)
			and is_equal_approx(spawner_fase_4.initial_additional_car_chance_percent, 25.0)
			and is_equal_approx(spawner_fase_4.chance_reduction_percent, 50.0)
			and is_equal_approx(spawner_fase_4.distance_between_cars, 10.0)
			and is_equal_approx(spawner_fase_4.shiny_car_chance_percent, 5.0),
			"Fase 4 conserva todas as probabilidades e distâncias da Fase 2")
	conferir(spawner_fase_4.spawn_container_path == NodePath("../Trafego")
			and spawner_fase_4.spawn_position.is_equal_approx(Vector2(1480.0, 497.0)),
			"Fase 4 envia os carros ao tráfego no mesmo ponto de pista da Fase 2")
	conferir(spawner_fase_4.is_spawning(), "a corrida inicia o gerenciador automaticamente")
	spawner_fase_4.stop_spawning()
	var esquina_teste := Node2D.new()
	fase_4._ao_chegar_na_esquina(esquina_teste, false)
	esquina_teste.free()
	conferir(not spawner_fase_4.is_spawning(), "o gerenciador pausa ao chegar ao semáforo")
	fase_4._iniciar_corrida()
	conferir(spawner_fase_4.is_spawning(), "o gerenciador reinicia ao retomar a corrida")
	spawner_fase_4.stop_spawning()
	spawner_fase_4.initial_additional_car_chance_percent = 0.0
	conferir(spawner_fase_4._resolve_spawn_container() == fase_4.get_node("Trafego"),
			"o ponto de spawn da Fase 4 usa o contêiner de tráfego")
	conferir(spawner_fase_4._spawn_sequence() == 1, "Fase 4 gera um carro com o gerenciador compartilhado")
	var carros_fase_4 := _carros_em(fase_4.get_node("Trafego"))
	conferir(carros_fase_4.size() == 1 and is_equal_approx(carros_fase_4[0].position.y, 497.0),
			"o carro da Fase 4 nasce alinhado à altura da pista")
	var quantidades_de_postes := [1, 2, 2, 1]
	for indice in range(fase_4.trechos.size()):
		var quantidade_de_postes := 0
		for cena in fase_4.trechos[indice].obstaculos:
			if cena != null:
				quantidade_de_postes += 1
				conferir(cena == POSTE_CAIDO, "a lista de obstáculos da Fase 4 conserva os postes caídos")
		conferir(quantidade_de_postes == quantidades_de_postes[indice],
				"o trecho %d conserva seu número original de postes" % indice)
	fase_4.obstaculo = 0
	var trafego_fase_4: Node2D = fase_4.get_node("Trafego")
	var trafego_antes_dos_slots_vazios: int = trafego_fase_4.get_child_count()
	fase_4._criar_obstaculo()
	conferir(trafego_fase_4.get_child_count() == trafego_antes_dos_slots_vazios
			and fase_4.obstaculo == 1, "slot antigo de carro é pulado sem alterar a cadência dos obstáculos")
	fase_4._criar_obstaculo()
	var postes_ativos: Array = trafego_fase_4.get_children().filter(func(item: Node) -> bool: return item is Area2D)
	var poste_no_trafego: Area2D = postes_ativos[0] as Area2D if not postes_ativos.is_empty() else null
	conferir(poste_no_trafego != null and is_equal_approx(poste_no_trafego.position.y, 598.0),
			"o spawn de postes existente continua funcionando na Fase 4")
	fase_4.queue_free()
	await process_frame


func _carros_em(container: Node2D) -> Array[Node2D]:
	var carros: Array[Node2D] = []
	for filho in container.get_children():
		if filho is AnimatableBody2D and filho.is_in_group("car_platform"):
			carros.append(filho)
	return carros


func _limpar_carros(container: Node2D) -> void:
	for carro in _carros_em(container):
		carro.free()
