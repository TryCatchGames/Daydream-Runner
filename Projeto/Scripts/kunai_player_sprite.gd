extends AnimatedSprite2D

## Monta as animações de kunai usando os quadros já existentes nos assets.
## Os nomes seguem o contrato usado por playerTutorial.gd.

func _enter_tree() -> void:
	sprite_frames = build_frames()
	animation = &"Aparecendo"


static func build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	_add_numbered(frames, &"Aparecendo", "Kunai-Teleport", "kunai", 1, 16, 12.0, false)
	_add_numbered(frames, &"Attack1Sword", "Kunai-Attack1", "kunai", 1, 6, 16.0, false)
	_add_numbered(frames, &"Attack2Sword", "Kunai-Attack2", "kunai", 1, 6, 16.0, false)
	_add_numbered(frames, &"Attack3Sword", "Kunai-Attack3", "kunai", 1, 6, 16.0, false)
	_add_numbered(frames, &"Dash", "Katana-Dash", "dash", 1, 7, 12.0, false)
	_add_numbered(frames, &"Fall", "Kunai-Jump", "kunai", 9, 12, 12.0, true)
	_add_numbered(frames, &"Idle", "Kunai-Idle", "kunai", 1, 8, 12.0, true)
	_add_numbered(frames, &"Jump", "Kunai-Jump", "kunai", 1, 12, 12.0, true)
	_add_numbered(frames, &"Running", "Kunai-Move", "kunai", 2, 8, 12.0, true)
	return frames


static func _add_numbered(
	frames: SpriteFrames,
	animation_name: StringName,
	folder: String,
	suffix: String,
	first_frame: int,
	last_frame: int,
	speed: float,
	loop: bool
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, speed)
	frames.set_animation_loop(animation_name, loop)
	for frame_number in range(first_frame, last_frame + 1):
		var texture_path := "res://Sprites/frames/%s/%02d%s.png" % [
			folder,
			frame_number,
			suffix,
		]
		var frame_texture := load(texture_path) as Texture2D
		if frame_texture == null:
			push_error("Quadro de animação ausente: %s" % texture_path)
			continue
		frames.add_frame(animation_name, frame_texture)
