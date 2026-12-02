extends Node2D

func _on_boss_died() -> void:
	var player := get_node_or_null("Player")
	if player != null and not player.is_queued_for_deletion():
		player.clear_jump_buffer()
	# O chefe se remove ao terminar a animação de morte.
	await $Boss1.tree_exited
	if is_inside_tree() and get_tree().current_scene == self:
		PhaseTransition.begin.call_deferred(get_tree(), 3, 4, "res://Scenes/Fases/Level_4.tscn")
