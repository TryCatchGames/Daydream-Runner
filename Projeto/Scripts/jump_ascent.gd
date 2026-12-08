extends RefCounted

const DEFAULT_MULTIPLIER := 1.25


static func launch_velocity(base_velocity: float, gravity_step: float, multiplier: float) -> float:
	# O primeiro quadro move com o impulso inteiro. Compensa a diferença
	# entre somar os passos discretos e integrar a curva contínua.
	return base_velocity * multiplier + gravity_step * multiplier * (multiplier - 1.0) * 0.5


static func gravity_for_tick(velocity_y: float, gravity_step: float, multiplier: float) -> float:
	if velocity_y >= 0.0 or gravity_step <= 0.0:
		return gravity_step
	var ascent_step := gravity_step * multiplier * multiplier
	# Se o ápice cair dentro deste passo, só a fração ascendente usa o fator.
	var ascent_fraction := minf(-velocity_y / ascent_step, 1.0)
	return lerpf(gravity_step, ascent_step, ascent_fraction)
