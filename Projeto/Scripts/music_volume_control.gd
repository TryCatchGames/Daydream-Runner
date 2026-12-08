extends PanelContainer

const SPEAKER_ON := preload("res://Sprites/HUD/music_speaker.png")
const SPEAKER_MUTED := preload("res://Sprites/HUD/music_muted.png")
const MusicSettingsService := preload("res://Scripts/music_settings.gd")
const InputService := preload("res://Scripts/game_input.gd")

@onready var _music_settings: MusicSettingsService = get_node("/root/MusicSettings")
@onready var _input: InputService = get_node("/root/GameInput")
@onready var _mute: Button = $Contents/VolumeRow/Mute
@onready var _slider: HSlider = $Contents/VolumeRow/Volume
@onready var _percent: Label = $Contents/VolumeRow/Percent
@onready var _focus_outline: Panel = $Contents/VolumeRow/Volume/FocusOutline


func _ready() -> void:
	_mute.pressed.connect(_music_settings.toggle_mute)
	_slider.value_changed.connect(_on_slider_changed)
	_slider.focus_entered.connect(_update_focus)
	_slider.focus_exited.connect(_update_focus)
	_input.menu_input_changed.connect(_on_menu_input_changed)
	_music_settings.volume_changed.connect(_sync_controls)
	_sync_controls(_music_settings.get_volume_percent())


func _on_slider_changed(value: float) -> void:
	_music_settings.set_volume_percent(int(value))


func _on_menu_input_changed(_mode: InputService.MenuInput) -> void:
	_update_focus()


func _update_focus() -> void:
	_focus_outline.visible = _slider.has_focus() and _input.menu_input != InputService.MenuInput.MOUSE


func _sync_controls(percent: int) -> void:
	_slider.set_value_no_signal(percent)
	_percent.text = "%d%%" % percent
	var muted := _music_settings.is_music_muted()
	_mute.icon = SPEAKER_MUTED if muted else SPEAKER_ON
	_mute.tooltip_text = "Restaurar música" if muted else "Silenciar música"
