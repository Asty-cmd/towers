@tool
class_name Troop
extends Unit
## A troop walking the lane. Each kind is an inherited scene of troop_base.tscn
## with its own Model and stats. What it attacks first is the
## TargetingComponent's group order (sapper.tscn puts towers first).

@export_group("Troop")
@export var move_speed := 2.7
## Gap kept behind the ally ahead in the same column (Guardians need more room).
@export var body_spacing := 1.05
## Reach against towers and bases.
@export var structure_range := 2.6
## Paid to the team that kills this troop.
@export var bounty := 3

@export_group("Components")
@export var mover: MoverComponent


## Called by Match right after spawning.
func setup(_team: int, _path: PackedVector3Array, _spawn_offset: float, _column_offset: float, _health_bonus: float, _damage_bonus: float) -> void:
	# TODO: team = team; health.reset(max_health * (1 + health_bonus)); apply_stats(health_bonus, damage_bonus)
	#       mover.path = path; mover.progress = spawn_offset; mover.column_offset = column_offset; mover.place()
	pass


func advancement() -> float:
	return mover.progress if mover else 0.0


func structure_reach() -> float:
	return structure_range


func apply_slow(strength: float, duration: float) -> void:
	if mover:
		mover.apply_slow(strength, duration)
