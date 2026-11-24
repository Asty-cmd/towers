@tool
class_name HealthBar3D
extends Node3D
## Billboard health bar above a unit. Hidden at full health unless `always_visible`
## (the selected tower turns it on).

@export var health: HealthComponent
@export var always_visible := false
@export var healthy_color := Color("a9bba0")
@export var low_color := Color("b58278")
@export_range(0.0, 1.0) var low_threshold := 0.35

@onready var _fill: MeshInstance3D = $Fill


func _ready() -> void:
	if Engine.is_editor_hint() or health == null:
		return
	health.health_changed.connect(_on_health_changed)
	_on_health_changed(health.current, health.max_health)


func _on_health_changed(_current: float, _maximum: float) -> void:
	# TODO: ratio = clamp(current / maximum); _fill.scale.x = maxf(ratio, 0.001)
	#       tint the fill material healthy/low by low_threshold
	#       visible = always_visible or ratio < 1.0
	pass
