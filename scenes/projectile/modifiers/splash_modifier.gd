extends "res://scenes/projectile/projectile_modifier.gd"
## Cannon shells burst on impact and damage every enemy troop within `radius`.

@export var radius := 2.0


func _init(value: float = 2.0) -> void:
	radius = value


func apply(projectile: Node) -> void:
	projectile.splash_radius = radius
	projectile.color = Color("d9874e")
	projectile.size = 0.34
