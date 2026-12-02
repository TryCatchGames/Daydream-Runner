extends Sprite2D

const TEMPO_FLASH := 0.15
const INTERVALO_ENTRE_FLASHES := 0.15
const TEMPO_CORIGINAL := 1.5

const TINTA_BRANCA := Color(1.0, 1.0, 1.0, 0.9)
const TINTA_VERMELHA := Color(1.0, 0.02, 0.02, 0.9)
const TINTA_ORIGINAL := Color(1.0, 1.0, 1.0, 0.0)


func _ready() -> void:
	if not material is ShaderMaterial:
		return

	var ciclo := create_tween().set_loops()
	_adicionar_flash(ciclo, TINTA_BRANCA, true)
	_adicionar_flash(ciclo, TINTA_BRANCA, false)
	_adicionar_flash(ciclo, TINTA_VERMELHA, true)
	_adicionar_flash(ciclo, TINTA_VERMELHA, false)
	ciclo.tween_interval(TEMPO_CORIGINAL)


func _adicionar_flash(ciclo: Tween, cor: Color, adicionar_intervalo: bool) -> void:
	ciclo.tween_callback(_definir_tinta.bind(cor))
	ciclo.tween_interval(TEMPO_FLASH)
	ciclo.tween_callback(_definir_tinta.bind(TINTA_ORIGINAL))
	if adicionar_intervalo:
		ciclo.tween_interval(INTERVALO_ENTRE_FLASHES)


func _definir_tinta(cor: Color) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter("flash_tint", cor)
