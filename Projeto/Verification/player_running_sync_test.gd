extends SceneTree

const LEVEL_2 := preload("res://Scenes/Fases/Level_2.tscn")
const LEVEL_4 := preload("res://Scenes/Fases/Level_4.tscn")
const PLAYER := preload("res://Scenes/Personagens/player.tscn")
const OUTRAS_FASES := [
	"res://Scenes/Fases/Tutorial.tscn",
	"res://Scenes/Fases/Level_1.tscn",
	"res://Scenes/Fases/Level_3.tscn",
	"res://Scenes/Fases/BossFight.tscn",
	"res://Scenes/Fases/FaseBatalha.tscn",
]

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
	conferir(not bool(jogador_base.get("sincronizar_corrida_com_piso")), "sincronização dinâmica desativada por padrão")
	jogador_base.free()
	for caminho in OUTRAS_FASES:
		var cena := (load(caminho) as PackedScene).instantiate()
		var jogador := cena.get_node_or_null("Player")
		if jogador != null and jogador.get("sincronizar_corrida_com_piso") != null:
			conferir(not bool(jogador.get("sincronizar_corrida_com_piso")), "%s mantém a sincronização desativada" % caminho.get_file())
		cena.free()

	var fase_2 := LEVEL_2.instantiate()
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

	var fase_4 := LEVEL_4.instantiate()
	var jogador_4 := fase_4.get_node("Player") as CharacterBody2D
	conferir(bool(jogador_4.get("sincronizar_corrida_com_piso")), "sincronização habilitada somente na instância da Fase 4")
	conferir(jogador_4.position.is_equal_approx(Vector2(365, 610)), "posição do jogador da Fase 4 preservada")
	conferir(jogador_4.scale.is_equal_approx(Vector2(2.4, 2.4)), "escala do jogador da Fase 4 preservada")
	conferir(jogador_4.get_node("AnimatedSprite2D").position.is_equal_approx(Vector2(-23, -56)), "offset vertical do sprite da Fase 4 preservado")
	conferir(is_equal_approx(fase_4.get_node("Esteira/Chao/Piso").position.y, 615.0), "altura do chão da Fase 4 preservada")
	root.add_child(fase_4)
	await process_frame
	for _i in 80:
		await physics_frame

	var sprite_4 := jogador_4.get_node("AnimatedSprite2D") as AnimatedSprite2D
	conferir(is_equal_approx(fase_4.esteira.CAR_SPEED, 400.0), "velocidade atual da esteira da Fase 4 preservada")
	sprite_4.play(&"Running")
	jogador_4.velocity.x = 200.0
	jogador_4.call("_update_running_animation_speed")
	conferir(is_equal_approx(sprite_4.speed_scale, 600.0 / 720.0), "cadência frontal sincronizada com o deslocamento real da Fase 4")

	jogador_4.velocity.x = 100.0
	jogador_4.call("_update_running_animation_speed")
	conferir(is_equal_approx(sprite_4.speed_scale, 500.0 / 720.0), "cadência acompanha uma velocidade intermediária")

	jogador_4.velocity.x = -700.0
	jogador_4.call("_update_running_animation_speed")
	conferir(is_equal_approx(sprite_4.speed_scale, 300.0 / 720.0), "cadência considera movimento contrário à esteira")

	fase_4.esteira.set_scrolling_enabled(false)
	jogador_4.velocity.x = 400.0
	jogador_4.call("_update_running_animation_speed")
	conferir(is_equal_approx(sprite_4.speed_scale, 400.0 / 720.0), "corrida sincronizada com a esteira parada")

	for animacao in [&"Jump", &"Fall", &"Dash", &"Attack1Sword", &"Idle"]:
		sprite_4.play(animacao)
		conferir(is_equal_approx(sprite_4.speed_scale, 1.0), "velocidade original restaurada em %s" % animacao)

	fase_4.esteira.set_scrolling_enabled(true)
	jogador_4.velocity = Vector2.ZERO
	sprite_4.play(&"Idle")
	Input.action_press("mover_tras")
	await physics_frame
	conferir(sprite_4.animation == &"Running", "corrida real ao mover para a direita")
	conferir(is_equal_approx(sprite_4.speed_scale, 600.0 / 720.0), "velocidade real sincronizada ao mover para a direita")
	Input.action_release("mover_tras")
	Input.action_press("mover_frente")
	await physics_frame
	conferir(sprite_4.animation == &"Running", "corrida real ao mudar de direção")
	conferir(is_equal_approx(sprite_4.speed_scale, 300.0 / 720.0), "velocidade real sincronizada ao mudar de direção")
	Input.action_release("mover_frente")

	await physics_frame
	fase_4.queue_free()
	await process_frame
	if falhas > 0:
		printerr("Verificação da animação: %d falha(s)." % falhas)
		quit(1)
		return
	print("Verificação da animação: aprovada.")
	quit()
