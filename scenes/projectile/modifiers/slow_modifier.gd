extends "res://scenes/projectile/projectile_modifier.gd"
## Frost bolts slow the troop they hit: `amount` 0.45 means 45 % slower, for
## `duration` seconds.

@export var amount := 0.45
@export var duration := 2.0


func _init(value: float = 0.45, seconds: float = 2.0) -> void:
	amount = value
	duration = seconds


func style(stats: Resource) -> void:
	stats.color = Color("a9d8f5")


func on_hit(_projectile: Node3D, troop: Node3D) -> void:
	troop.apply_slow(amount, duration)
