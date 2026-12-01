extends SceneTree
## Execute com --fixed-fps 60. Com renderização, o próprio carro dispara screen_entered.

const LEVEL := preload("res://Scenes/Fases/Level_1.tscn")
const TOLERANCE := 0.01
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FALHA: ", message)


func phases(layers: Array) -> Array[float]:
	var offsets: Array[float] = []
	for layer: SceneryLoopLayer in layers:
		offsets.append(layer.runtime_renderer.scroll_offset.x)
	return offsets


func check_step(layers: Array, start: Array[float], distance: float) -> void:
	for i in layers.size():
		var layer: SceneryLoopLayer = layers[i]
		var period := layer.runtime_renderer.repeat_size.x
		var actual := layer.runtime_renderer.scroll_offset.x
		var error := wrapf(actual - start[i] + distance * layer.speed_multiplier,
				-period / 2, period / 2)
		check(absf(error) < TOLERANCE, "%s: erro de fase %.3f px" % [layer.name, error])


func press_action(action: StringName) -> void:
	await process_frame
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)


func set_d_pressed(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_D
	event.physical_keycode = KEY_D
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func run() -> void:
	change_scene_to_packed(LEVEL)
	await scene_changed
	var level = current_scene
	var belt = level.esteira
	var ground: StaticBody2D = belt.get_node("Chao")
	var events: Node2D = belt.get_node("EventosVisuais")
	var car = level.get_node("Carros/CarroAzul")
	var notifier: VisibleOnScreenNotifier2D = car.notifier
	var pickup: Node2D = level.get_node("Invincibility")
	var layers := [belt.get_node("Ceu"), belt.get_node("Predios"), belt.get_node("Estrada")]
	var initial := phases(layers)
	var ground_transform := ground.global_transform
	var belt_transform: Transform2D = belt.global_transform
	var event_start := events.position.x
	var car_start: float = car.global_position.x
	var pickup_start := pickup.position.x
	check(level.label_tutorial.visible and not level.player.can_move, "Instrução inicial")
	for i in 5:
		await physics_frame
	check(belt.get_scroll_speed() == 0 and car.global_position.x == car_start
			and pickup.position.x == pickup_start and events.position.x == event_start,
			"Esteira, carro, evento e power-up aguardam o movimento")
	check_step(layers, initial, 0)

	# Um toque curto também deve permitir o salto quando o carro chegar.
	await process_frame
	set_d_pressed(true)
	await process_frame
	await process_frame
	set_d_pressed(false)
	check(level.current_state == level.State.WAITING_CAR and level.player.can_move
			and not level.label_tutorial.visible, "Comando de movimento libera a corrida")
	for i in 6:
		await physics_frame
	var distance := event_start - events.position.x
	check(distance > 0 and belt.get_scroll_speed() == 400, "Evento acompanha a corrida")
	check_step(layers, initial, distance)
	check(absf((car_start - car.global_position.x) - 700.0 / 400.0 * distance) < TOLERANCE,
			"Carro anda a 700 px/s com cenário a 400 px/s")
	check(absf(pickup_start - pickup.position.x - pickup.get("scroll_speed") / 400.0 * distance)
			< TOLERANCE, "Power-up acompanha a corrida com sua própria velocidade")
	for i in 180:
		if level.current_state == level.State.JUMP_STEP:
			break
		# O backend headless não produz notificações de visibilidade.
		if DisplayServer.get_name() == "headless":
			var bounds := notifier.get_global_transform_with_canvas() * notifier.rect
			if bounds.position.x <= root.get_visible_rect().end.x:
				notifier.screen_entered.emit()
		await process_frame
	check(level.current_state == level.State.JUMP_STEP and not level.player.can_move
			and level.label_tutorial.visible and belt.get_scroll_speed() == 0,
			"Entrada do primeiro carro exibe a instrução de salto")
	var paused := phases(layers)
	var stopped_car: float = car.position.x
	var stopped_pickup := pickup.position.x
	var stopped_event := events.position.x
	for i in 6:
		await physics_frame
	check_step(layers, paused, 0)
	check(car.position.x == stopped_car and pickup.position.x == stopped_pickup
			and events.position.x == stopped_event, "Elementos parados durante a instrução de salto")
	for i in 180:
		if level.player.is_on_floor():
			break
		await physics_frame
	var jump_start: float = level.player.position.y
	check(level.player.is_on_floor(), "O jogador aguarda o salto sobre o chão da fase")
	await press_action(&"pular")
	check(level.current_state == level.State.FINISHED and level.player.can_move
			and not level.label_tutorial.visible, "Salto encerra o tutorial")
	for i in 4:
		await physics_frame
	check(level.player.position.y < jump_start, "O jogador sai do chão com o comando de salto")
	check(events.position.x < stopped_event, "Retoma a partir da pausa")
	check_step(layers, paused, stopped_event - events.position.x)

	# Sem awaits durante a travessia: só a esteira avança. Isola o loop do
	# despawn normal de carros/power-ups e da progressão do jogador.
	var descendants := level.find_children("*", "", true, false)
	var frentes: Node2D = belt.fachadas.get_node("FachadasVisiveis")
	var filhos_iniciais := frentes.get_children()
	var estrutura := descendants.filter(func(no: Node) -> bool: return not frentes.is_ancestor_of(no))
	# Exercita o renderizador ilimitado isoladamente além do fim do percurso.
	belt.percurso.parar_no_fim = false
	var connections := notifier.screen_entered.get_connections()
	var resource_count := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	for layer: SceneryLoopLayer in layers:
		var period := layer.runtime_renderer.repeat_size.x
		for lap in 3:
			var start := phases(layers)
			var before := events.position.x
			# Termina 1 px antes da emenda e cruza com outro passo de 2 px.
			var travel := fposmod(layer.runtime_renderer.scroll_offset.x - 1.0, period)
			belt._physics_process(travel / 400.0)
			check(absf(layer.runtime_renderer.scroll_offset.x - 1.0) < TOLERANCE,
					"%s: último pixel antes da emenda" % layer.name)
			belt._physics_process(2.0 / 400.0)
			check_step(layers, start, travel + 2.0)
			check(absf(before - events.position.x - travel - 2.0) < 0.05,
					"Eventos independentes mantêm o deslocamento contínuo na emenda")
	check(ground.global_transform == ground_transform and belt.global_transform == belt_transform,
			"Chão e raiz preservam a transformação inicial")
	var atual := level.find_children("*", "", true, false)
	check(atual.filter(func(no: Node) -> bool: return not frentes.is_ancestor_of(no)) == estrutura,
			"Mesmos nós estruturais após nove emendas")
	check(frentes.get_child_count() <= filhos_iniciais.size() + 3,
			"Fachadas fora da janela não acumulam após nove emendas")
	check(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) == resource_count,
			"As voltas mantêm a quantidade de recursos")
	check(notifier.screen_entered.get_connections() == connections and connections.size() == 1,
			"Carro mantém uma conexão de entrada na tela")
	check(level.current_state == level.State.FINISHED, "Voltas não rearmam o tutorial")

	var old_belt: WeakRef = weakref(belt)
	reload_current_scene()
	await scene_changed
	var restarted = current_scene.esteira
	check(old_belt.get_ref() == null and get_nodes_in_group("esteira") == [restarted],
			"Reinício libera a esteira anterior")
	check(current_scene.current_state == current_scene.State.MOVE_STEP
			and current_scene.label_tutorial.visible and restarted.get_scroll_speed() == 0,
			"Reinício recupera a instrução e a pausa iniciais")
	var restarted_layers := [restarted.get_node("Ceu"), restarted.get_node("Predios"),
			restarted.get_node("Estrada")]
	check_step(restarted_layers, initial, 0)
	restarted.CAR_SPEED *= 0.5
	await press_action(&"mover_frente")
	check(restarted.get_scroll_speed() == 200, "Tutorial respeita a velocidade configurada na esteira")
	for i in 4:
		await physics_frame
	var restarted_event: Node2D = restarted.get_node("EventosVisuais")
	check(restarted_event.position.x < event_start, "A nova fase volta a correr")
	check_step(restarted_layers, initial, event_start - restarted_event.position.x)
	print("LEVEL_1_LOOP: ", "PASS" if failures == 0 else "%d falhas" % failures)
	quit(0 if failures == 0 else 1)
