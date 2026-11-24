class_name MoverComponent
extends Node
## Walks a troop along its lane path (Board.lane_path) toward the enemy base.
## Holds still while the TargetingComponent has a target, keeps spacing behind
## allies ahead in the same column, and runs out Frost slows.

@export var targeting: TargetingComponent

## World points from this team's base to the enemy's.
var path := PackedVector3Array()
## Distance travelled along `path`.
var progress := 0.0
## Sideways offset from the lane centre (formation column).
var column_offset := 0.0
var slow_remaining := 0.0
var slow_factor := 1.0

@onready var troop: Troop = get_parent()


func tick(_dt: float) -> void:
	# TODO: slow_remaining = maxf(0.0, slow_remaining - dt); if slow_remaining == 0.0: slow_factor = 1.0
	#       if targeting and targeting.has_target(): return
	#       var next := progress + troop.move_speed * speed_multiplier() * dt
	#       for each living ally Troop in group "troops" with the same column_offset and mover.progress > progress + 0.001:
	#           next = minf(next, ally.mover.progress - maxf(troop.body_spacing, ally.body_spacing))
	#       progress = clampf(maxf(progress, next), 0.0, path_length()); place()
	#       Port: game/duel_match.gd _advance_troop and _spacing.
	pass


## Strongest slow wins; a new hit refreshes the duration.
func apply_slow(strength: float, duration: float) -> void:
	slow_factor = minf(slow_factor, 1.0 - strength)
	slow_remaining = maxf(slow_remaining, duration)


func speed_multiplier() -> float:
	return slow_factor if slow_remaining > 0.0 else 1.0


func place() -> void:
	if path.size() >= 2:
		troop.global_position = point_at(progress, column_offset)


func path_length() -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## World point `distance` along the path, shifted `lateral` sideways.
func point_at(distance: float, lateral: float) -> Vector3:
	if path.is_empty():
		return Vector3.ZERO
	var left := distance
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var segment := a.distance_to(b)
		if left <= segment or i == path.size() - 1:
			var dir := (b - a).normalized() if segment > 0.0 else Vector3.RIGHT
			var t := clampf(left / segment, 0.0, 1.0) if segment > 0.0 else 0.0
			return a.lerp(b, t) + Vector3(-dir.z, 0.0, dir.x) * lateral
		left -= segment
	return path[0]
