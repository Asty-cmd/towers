extends "res://scenes/projectile/projectile_modifier.gd"
## Frost bolts slow the troop they hit: `amount` 0.45 means 45 % slower, for
## `duration` seconds.

@export var amount := 0.45
@export var duration := 2.0


func _init(value: float = 0.45, seconds: float = 2.0) -> void:
	amount = value
	duration = seconds


func apply(projectile: Node) -> void:
	projectile.slow = amount
	projectile.slow_time = duration
	projectile.color = Color("a9d8f5")
