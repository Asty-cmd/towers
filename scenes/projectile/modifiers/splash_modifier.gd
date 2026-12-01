extends "res://scenes/projectile/projectile_modifier.gd"
## Cannon shells burst on impact and damage every enemy troop within `radius`.

@export var radius := 2.0


func _init(value: float = 2.0) -> void:
	radius = value


func apply(stats: Resource) -> void:
	stats.splash_radius = radius
	stats.color = Color("d9874e")
	stats.size = 0.34
