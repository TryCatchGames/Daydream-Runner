extends CanvasLayer

@export_group("CRT")
@export var crt_enabled := true:
	set(value):
		crt_enabled = value
		if is_node_ready():
			_screen_overlay.visible = value

@export_subgroup("Intensidade dos efeitos")
@export_range(0.0, 0.25, 0.005) var scanline_intensity := 0.09:
	set(value):
		scanline_intensity = value
		_sync_shader_parameters()
@export_range(0.0, 0.003, 0.0001) var rgb_shift_intensity := 0.0008:
	set(value):
		rgb_shift_intensity = value
		_sync_shader_parameters()
@export_range(0.0, 0.5, 0.01) var vignette_intensity := 0.14:
	set(value):
		vignette_intensity = value
		_sync_shader_parameters()
@export_range(0.0, 0.3, 0.005) var phosphor_glow_intensity := 0.08:
	set(value):
		phosphor_glow_intensity = value
		_sync_shader_parameters()
@export_range(0.0, 0.03, 0.001) var screen_curvature := 0.008:
	set(value):
		screen_curvature = value
		_sync_shader_parameters()
@export_range(0.0, 0.03, 0.001) var flicker_intensity := 0.008:
	set(value):
		flicker_intensity = value
		_sync_shader_parameters()

@onready var _screen_overlay: ColorRect = $ScreenOverlay
@onready var _crt_material: ShaderMaterial = _screen_overlay.material as ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 128
	_screen_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_overlay.visible = crt_enabled
	_sync_shader_parameters()


func _sync_shader_parameters() -> void:
	if not is_node_ready() or _crt_material == null:
		return
	_crt_material.set_shader_parameter("scanline_intensity", scanline_intensity)
	_crt_material.set_shader_parameter("rgb_shift_intensity", rgb_shift_intensity)
	_crt_material.set_shader_parameter("vignette_intensity", vignette_intensity)
	_crt_material.set_shader_parameter("phosphor_glow_intensity", phosphor_glow_intensity)
	_crt_material.set_shader_parameter("screen_curvature", screen_curvature)
	_crt_material.set_shader_parameter("flicker_intensity", flicker_intensity)
