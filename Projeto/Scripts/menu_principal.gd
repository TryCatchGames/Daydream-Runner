extends Control

@export var terminou: bool = false

const SAVES := "res://Scenes/Menus/selecionar_save.tscn"
const FIRST_STAGE := "res://Scenes/Fases/Level_1.tscn"
const EXTRAS := "res://Scenes/Menus/extras.tscn"
const MENU_SPEAKER := preload("res://Sprites/HUD/menu_speaker.png")
const MENU_SPEAKER_MUTED := preload("res://Sprites/HUD/menu_speaker_muted.png")
const MENU_CRT_ON := preload("res://Sprites/HUD/menu_crt_on.png")
const MENU_CRT_OFF := preload("res://Sprites/HUD/menu_crt_off.png")

@onready var _music_button: Button = $MusicMute
@onready var _crt_button: Button = $CRTToggle


func _ready() -> void:
	SaveManager.end_temporary_campaign()
	$Jogar.pressed.connect(_start_game)
	$CarregarJogo.pressed.connect(_open_saves)
	$Extras.pressed.connect(_open_extras)
	$Sair.pressed.connect(get_tree().quit)
	_music_button.pressed.connect(MusicSettings.toggle_menu_mute)
	MusicSettings.volume_changed.connect(_update_music_button)
	_update_music_button()
	_crt_button.pressed.connect(_toggle_crt)
	_update_crt_button()
	$Jogar.grab_focus()
	MenuEntrance.reveal(self, [$Logo, $Portrait, $Jogar, $CarregarJogo, $Extras, $Sair])
	_animate_glint()


func _update_music_button(_percent: int = 0) -> void:
	var muted := MusicSettings.is_menu_muted()
	_music_button.icon = MENU_SPEAKER_MUTED if muted else MENU_SPEAKER
	_music_button.tooltip_text = "Reativar músicas do jogo" if muted else "Silenciar músicas do jogo"
	_music_button.accessibility_name = _music_button.tooltip_text


func _toggle_crt() -> void:
	CRTEffect.toggle_crt()
	_update_crt_button()


func _update_crt_button() -> void:
	var enabled = CRTEffect.crt_enabled
	_crt_button.icon = MENU_CRT_ON if enabled else MENU_CRT_OFF
	_crt_button.tooltip_text = "Desativar efeito CRT" if enabled else "Ativar efeito CRT"
	_crt_button.accessibility_name = _crt_button.tooltip_text


func _open_saves() -> void:
	get_tree().change_scene_to_file(SAVES)


func _start_game() -> void:
	SaveManager.start_temporary_campaign()
	var error := get_tree().change_scene_to_file(FIRST_STAGE)
	if error != OK:
		SaveManager.clear_active_slot()
		push_error("Não foi possível abrir o Tutorial: %s" % error_string(error))


func _open_extras() -> void:
	get_tree().set_meta("terminou", terminou or SaveManager.is_game_completed())
	get_tree().change_scene_to_file(EXTRAS)


func _animate_glint() -> void:
	var glint := create_tween().set_loops()
	glint.tween_interval(2.4)
	glint.tween_property($Portrait/Glint, "self_modulate:a", 0.9, 0.12)
	glint.tween_property($Portrait/Glint, "self_modulate:a", 0.0, 0.3)
