extends SceneTree

const WATCHDOG_SCENE := preload("res://Scenes/Outros/LeftScreenExitWatchdog.tscn")
const CORRIDA_SCENES := [
	"res://Scenes/Fases/Tutorial.tscn",
]
const OFFICIAL_INDICATOR := "res://Scenes/Menus/offscreen_indicator.tscn"
const OFFICIAL_INDICATOR_SCENES := [
	"res://Scenes/Fases/Level_1.tscn",
	"res://Scenes/Fases/Level_2.tscn",
	"res://Scenes/Fases/Level_4.tscn",
]
const BATTLE_SCENES := [
	"res://Scenes/Fases/BossFight.tscn",
	"res://Scenes/Fases/Level_3.tscn",
	"res://Scenes/Fases/FaseBatalha.tscn",
]

class MockPlayer extends Node2D:
	signal died
	var health := 1

	func take_damage(amount: int) -> void:
		health = maxi(health - amount, 0)
		if health == 0:
			died.emit()
			queue_free()

var falhas := 0
var mortes := 0


func _initialize() -> void:
	verificar.call_deferred()


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas += 1
		printerr("FALHA: ", mensagem)


func _on_mock_player_died() -> void:
	mortes += 1


func verificar() -> void:
	root.size = Vector2i(1280, 720)
	var container := Node2D.new()
	container.name = "TestRoot"
	root.add_child(container)

	var player := MockPlayer.new()
	player.name = "Player"
	var sprite_frames := SpriteFrames.new()
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	sprite_frames.add_frame(&"default", texture)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = sprite_frames
	player.add_child(sprite)
	player.died.connect(_on_mock_player_died)
	container.add_child(player)

	var watchdog := WATCHDOG_SCENE.instantiate() as CanvasLayer
	container.add_child(watchdog)
	await process_frame
	var indicator := watchdog.get("_indicator") as Control
	conferir(indicator != null and not indicator.visible, "sem indicador enquanto o jogador estÃ¡ visÃ­vel")

	player.position.x = -50.0
	await process_frame
	await process_frame
	conferir(indicator.visible, "o indicador aparece quando o sprite sai completamente pela esquerda")
	conferir(float(watchdog.get("_remaining_seconds")) > 4.9, "a contagem comeÃ§a em 5 segundos")
	var indicator_y := indicator.position.y
	player.position.y = 320.0
	await process_frame
	conferir(indicator.position.y != indicator_y, "o indicador acompanha a altura do jogador")

	for _frame in 180:
		await process_frame
	var tempo_restante := float(watchdog.get("_remaining_seconds"))
	conferir(tempo_restante > 1.8 and tempo_restante < 2.2, "apÃ³s 3 segundos restam aproximadamente 2")

	player.position.x = 100.0
	await process_frame
	conferir(not indicator.visible, "o indicador some imediatamente no retorno Ã  tela")
	conferir(float(watchdog.get("_remaining_seconds")) > 4.9, "o retorno zera o temporizador")
	player.position.x = -50.0
	await process_frame
	await process_frame
	conferir(float(watchdog.get("_remaining_seconds")) > 4.9, "uma nova saÃ­da reinicia em 5 segundos")

	for _frame in 305:
		await process_frame
	conferir(mortes == 1, "permanecer fora por 5 segundos aciona a morte uma vez")
	conferir(not is_instance_valid(player) or player.health == 0, "a morte usa o dano normal do jogador")
	conferir(not indicator.visible, "o indicador some apÃ³s a morte")

	watchdog.queue_free()
	container.queue_free()
	await process_frame
	for scene_path in CORRIDA_SCENES:
		var scene := (load(scene_path) as PackedScene).instantiate()
		conferir(scene.get_node_or_null("LeftScreenExitWatchdog") is CanvasLayer, "%s ativa o sistema compartilhado" % scene_path.get_file())
		root.add_child(scene)
		await process_frame
		scene.set_physics_process(false)
		var phase_player := scene.get_node_or_null("Player") as CharacterBody2D
		if phase_player != null and scene.has_method("_physics_process"):
			phase_player.position.x = 1500.0
			scene.call("_physics_process", 0.0)
			conferir(phase_player.position.x <= 1190.0, "%s mantem o limite da direita" % scene_path.get_file())
			var phase_watchdog := scene.get_node("LeftScreenExitWatchdog") as CanvasLayer
			phase_watchdog.set_process(false)
			phase_watchdog.call("_kill_player")
			conferir(int(phase_player.get("health")) == 0, "%s usa a morte existente do jogador" % scene_path.get_file())
		else:
			conferir(false, "%s deixa o jogador acessivel para testar o limite" % scene_path.get_file())
		scene.queue_free()
		await process_frame
	for scene_path in OFFICIAL_INDICATOR_SCENES:
		var scene := (load(scene_path) as PackedScene).instantiate()
		var indicador := scene.get_node_or_null("HUD/PortadoCarro/OffscreenIndicator")
		var sobrevivencia := scene.get_node_or_null("SobrevivenciaForaDaTela")
		conferir(indicador != null and indicador.scene_file_path == OFFICIAL_INDICATOR
				and sobrevivencia != null and scene.get_node_or_null("LeftScreenExitWatchdog") == null,
				"%s usa o indicador oficial com um controlador" % scene_path.get_file())
		scene.free()
	for scene_path in BATTLE_SCENES:
		var scene := (load(scene_path) as PackedScene).instantiate()
		conferir(scene.get_node_or_null("LeftScreenExitWatchdog") == null, "%s não usa o indicador antigo" % scene_path.get_file())
		scene.free()

	if falhas > 0:
		printerr("LEFT_SCREEN_EXIT_WATCHDOG: ", falhas, " falha(s)")
		quit(1)
		return
	print("LEFT_SCREEN_EXIT_WATCHDOG: aprovado")
	quit()
