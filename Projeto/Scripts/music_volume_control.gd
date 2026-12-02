extends PanelContainer

const SPEAKER_ON := preload("res://Sprites/HUD/music_speaker.png")
const SPEAKER_MUTED := preload("res://Sprites/HUD/music_muted.png")

@onready var _mute: Button = $Contents/VolumeRow/Mute
@onready var _slider: HSlider = $Contents/VolumeRow/Volume
@onready var _percent: Label = $Contents/VolumeRow/Percent


func _ready() -> void:
	_mute.pressed.connect(MusicSettings.toggle_mute)
	_slider.value_changed.connect(_on_slider_changed)
	MusicSettings.volume_changed.connect(_sync_controls)
	_sync_controls(MusicSettings.get_volume_percent())


func _on_slider_changed(value: float) -> void:
	MusicSettings.set_volume_percent(int(value))


func _sync_controls(percent: int) -> void:
	_slider.set_value_no_signal(percent)
	_percent.text = "%d%%" % percent
	_mute.icon = SPEAKER_MUTED if percent == 0 else SPEAKER_ON
	_mute.tooltip_text = "Restaurar música" if percent == 0 else "Silenciar música"
