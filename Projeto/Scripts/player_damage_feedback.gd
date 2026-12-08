extends RefCounted

const DEFAULT_PROTECTION_DURATION := 0.8
const FLASH_DURATION := 0.12
const BLINK_INTERVAL := 0.07
const BLINK_OPACITY := 0.4

var _protection: Tween
var _flash: Tween
var _original_opacity := 1.0


func is_protected() -> bool:
	return _protection != null and _protection.is_valid()


func start(sprite: AnimatedSprite2D, duration: float) -> void:
	if duration > 0.0:
		_original_opacity = sprite.self_modulate.a
		_protection = sprite.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_protection.tween_method(_update_blink.bind(sprite), 0.0, duration, duration)
		_protection.tween_callback(_restore_opacity.bind(sprite))

	var material := sprite.material as ShaderMaterial
	if material == null:
		return
	if _flash != null:
		_flash.kill()
	material.set_shader_parameter(&"flash_amount", 1.0)
	_flash = sprite.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_flash.tween_method(
		func(amount: float) -> void: material.set_shader_parameter(&"flash_amount", amount),
		1.0, 0.0, FLASH_DURATION)


func clear(sprite: AnimatedSprite2D) -> void:
	if is_protected():
		_protection.kill()
		_restore_opacity(sprite)
	_protection = null
	if _flash != null:
		_flash.kill()
		_flash = null
		var material := sprite.material as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"flash_amount", 0.0)


func _update_blink(elapsed: float, sprite: AnimatedSprite2D) -> void:
	var interval := floori((elapsed - FLASH_DURATION) / BLINK_INTERVAL)
	var dimmed := elapsed >= FLASH_DURATION and interval % 2 == 0
	sprite.self_modulate.a = _original_opacity * (BLINK_OPACITY if dimmed else 1.0)


func _restore_opacity(sprite: AnimatedSprite2D) -> void:
	sprite.self_modulate.a = _original_opacity
