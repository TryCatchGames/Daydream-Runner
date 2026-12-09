@tool
extends CanvasLayer
## Conteúdo configurável na instância do HUD de cada fase.

@export var phase_name := "":
	set(value):
		phase_name = value
		_refresh_phase_header()
@export var phase_icon: Texture2D:
	set(value):
		phase_icon = value
		_refresh_phase_header()
@export var phase_accent := Color("#cab3d5"):
	set(value):
		phase_accent = value
		_refresh_phase_header()
## Prévia no editor. Em jogo, o desbloqueio do jogador controla as cargas.
@export var preview_shurikens := false:
	set(value):
		preview_shurikens = value
		_refresh_shuriken_preview()

@onready var _phase_header: HudNotice = $PhaseHeader
@onready var _shuriken_charges: Control = $Vitals/ShurikenCharges


func _ready() -> void:
	_refresh_phase_header()
	_refresh_shuriken_preview()


func _refresh_phase_header() -> void:
	if not is_node_ready():
		return
	_phase_header.text = phase_name
	_phase_header.icon = phase_icon
	_phase_header.accent = phase_accent


func _refresh_shuriken_preview() -> void:
	if Engine.is_editor_hint() and is_node_ready():
		_shuriken_charges.visible = preview_shurikens
