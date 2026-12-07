extends Node2D

@onready var boss: InimigoBossFinal = $inimigo_bossfinal
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	boss.phase_transition_impact.connect(_on_boss_phase_transition_impact)


func _on_boss_phase_transition_impact(shake_duration: float) -> void:
	camera.call("shake", shake_duration)
