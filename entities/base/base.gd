@tool
class_name Base
extends Unit
## A team's base wall with a small turret. Its health is the team's life total.
## Place one per team as a child of the level's Board (it snaps to a cell); set
## `team` on the instance and rotate the red base 180° on Y. The lane starts at
## the cell under it. Distance to a base is measured across the wall (local X).


func distance_from(point: Vector3) -> float:
	return absf(to_local(point).x)


## Called by Match at the start of a match.
func setup(_max_health: float) -> void:
	# TODO: health.reset(max_health); apply_stats()
	pass
