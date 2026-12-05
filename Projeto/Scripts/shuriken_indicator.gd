@tool
extends Control

## As duas texturas devem compartilhar a mesma proporção e alinhamento.
@export var empty_texture: Texture2D:
	set(value):
		empty_texture = value
		if is_node_ready():
			_update_textures()

@export var full_texture: Texture2D:
	set(value):
		full_texture = value
		if is_node_ready():
			_update_textures()

@export_range(0.0, 1.0, 0.001) var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_fill_material.set_shader_parameter(&"progress", progress)

@onready var _sprite: TextureRect = $Sprite
@onready var _fill_material: ShaderMaterial = _sprite.material as ShaderMaterial

var _fill_tween: Tween


func _ready() -> void:
	_update_textures()
	_fill_material.set_shader_parameter(&"progress", progress)


## Atualiza o preenchimento imediatamente e interrompe qualquer animação.
func set_progress(value: float) -> void:
	if _fill_tween != null:
		_fill_tween.kill()
		_fill_tween = null
	progress = value


## Anima do valor atual até target em duration segundos.
func animate_progress(target: float, duration: float) -> void:
	target = clampf(target, 0.0, 1.0)
	set_progress(progress)
	if duration <= 0.0 or not is_inside_tree() or progress == target:
		set_progress(target)
		return
	_fill_tween = create_tween()
	_fill_tween.tween_property(self, ^"progress", target, duration)


## Converte os tempos lidos do cooldown real em preenchimento.
func set_cooldown_remaining(remaining_seconds: float, total_seconds: float) -> void:
	var fraction := remaining_seconds / total_seconds if total_seconds > 0.0 else 0.0
	set_progress(1.0 - fraction)


func _update_textures() -> void:
	_sprite.texture = empty_texture if empty_texture != null else full_texture
	_fill_material.set_shader_parameter(
		&"full_texture", full_texture if full_texture != null else empty_texture
	)
