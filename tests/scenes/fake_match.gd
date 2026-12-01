extends RefCounted
## The few match members a projectile reads, so projectile scenes run without
## a board or a real match.

var time_scale := 1.0
var explosions := 0


func get_tower(_id: int) -> Dictionary:
	return {}


func report_explosion(_from: Vector3, _at: Vector3, _side: int) -> void:
	explosions += 1
