extends SceneTree

const LEVEL_2 := "res://Scenes/Fases/Level_2.tscn"
const LEVEL_4 := "res://Scenes/Fases/Level_4.tscn"
const PLAYER := preload("res://Scenes/Personagens/player.tscn")

var falhas := 0

func _initialize() -> void:
	verificar.call_deferred()

func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)

func verificar() -> void:
	var jogador_base := PLAYER.instantiate()
	var sprite_base := jogador_base.get_node("AnimatedSprite2D") as AnimatedSprite2D
	conferir(sprite_base.sprite_frames.get_frame_count(&"Running") == 8, "corrida da katana com o ciclo completo de 8 quadros")
	conferir(is_equal_approx(sprite_base.sprite_frames.get_animation_speed(&"Running"), 12.0), "corrida da katana a 12 FPS")
	jogador_base.free()

	var fase_2 := (load(LEVEL_2) as PackedScene).instantiate()
	var jogador_2 := fase_2.get_node("Player") as CharacterBody2D
	root.add_child(fase_2)
	await process_frame
	var sprite_2 := jogador_2.get_node("AnimatedSprite2D") as AnimatedSprite2D
	conferir(jogador_2.get_script().resource_path.ends_with("playerTutorial.gd"), "script de movimento da Fase 2 preservado")
	conferir(sprite_2.sprite_frames.get_frame_count(&"Running") == 8, "Fase 2 preserva seus 8 quadros de corrida")
	conferir(is_equal_approx(sprite_2.speed_scale, 1.0), "Fase 2 preserva a velocidade original da animação")
	conferir(is_equal_approx(fase_2.esteira.CAR_SPEED, 520.0), "velocidade real da esteira da Fase 2")
	conferir(jogador_2.position.is_equal_approx(Vector2(365, 610)), "posição do jogador da Fase 2 preservada")
	conferir(sprite_2.position.is_equal_approx(Vector2(-23, -56)), "offset vertical do sprite da Fase 2 preservado")
	conferir(is_equal_approx(fase_2.get_node("Esteira/Chao/Piso").position.y, 615.0), "altura do chão da Fase 2 preservada")
	fase_2.queue_free()
	await process_frame

	var fase_4 := (load(LEVEL_4) as PackedScene).instantiate()
	var jogador_4 = fase_4.get_node("Player")
	conferir(jogador_4.position.is_equal_approx(Vector2(365, 610)), "posição do jogador da Fase 4 preservada")
	conferir(jogador_4.scale.is_equal_approx(Vector2(2.4, 2.4)), "escala do jogador da Fase 4 preservada")
	conferir(jogador_4.get_node("AnimatedSprite2D").position.is_equal_approx(Vector2(-23, -56)), "offset vertical do sprite da Fase 4 preservado")
	conferir(is_equal_approx(fase_4.get_node("Esteira/Chao/Piso").position.y, 615.0), "altura do chão da Fase 4 preservada")
	root.add_child(fase_4)
	await process_frame
	for _i in 80:
		await physics_frame

	var sprite_4 := jogador_4.get_node("AnimatedSprite2D") as AnimatedSprite2D
	conferir(is_equal_approx(fase_4.esteira.CAR_SPEED, 520.0), "velocidade atual da esteira da Fase 4 preservada")
	for velocidade in [520.0, 200.0, 0.0]:
		fase_4.esteira.CAR_SPEED = velocidade
		fase_4.esteira.set_scrolling_enabled(velocidade > 0.0)
		jogador_4.tem_esteira = velocidade > 0.0
		for acao in [&"mover_tras", &"mover_frente"]:
			Input.action_press(acao)
			await physics_frame
			await physics_frame
			var contexto := "%s com a esteira a %.0f px/s" % [acao, velocidade]
			conferir(sprite_4.animation == &"Running", "animação de corrida ao usar " + contexto)
			conferir(sprite_4.flip_h == (acao == &"mover_frente"), "direção da corrida ao usar " + contexto)
			conferir(is_equal_approx(sprite_4.get_playing_speed(), 1.0), "velocidade do SpriteFrames ao usar " + contexto)
			Input.action_release(acao)

	jogador_4.start_exit_run()
	conferir(sprite_4.animation == &"Running" and is_equal_approx(sprite_4.get_playing_speed(), 1.0), "corrida de encerramento à velocidade do SpriteFrames")

	await physics_frame
	fase_4.queue_free()
	await process_frame
	if falhas > 0:
		printerr("Verificação da animação: %d falha(s)." % falhas)
		quit(1)
		return
	print("Verificação da animação: aprovada.")
	quit()
