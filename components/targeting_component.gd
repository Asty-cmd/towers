class_name TargetingComponent
extends Node
## Decides what the unit attacks. Looks through `target_groups` in order and
## uses the first group that has any enemy in reach, so the order is the
## priority (sapper.tscn lists towers first). Within that group `priority`
## picks one. Groups are scene-tree groups: troops, towers, bases.

enum Priority { FIRST, STRONGEST, NEAREST }

signal target_changed(target: Unit)

@export var target_groups: Array[StringName] = [&"troops"]
## Towers let the player cycle this in a match.
@export var priority := Priority.FIRST
## Minimum reach against bases, which are wide walls.
@export var base_reach := 1.5

var target: Unit

@onready var unit: Unit = get_parent()


func tick(_dt: float) -> void:
	# TODO: var found := find_target(); if found != target: target = found; target_changed.emit(target)
	pass


func find_target() -> Unit:
	# TODO: for group in target_groups:
	#         best = null; for other in get_tree().get_nodes_in_group(group):
	#           skip same team, dead, or Unit.reach_between(unit, other) > reach_for(group)
	#           keep the highest score(other, distance)
	#         if best: return best
	#       return null
	#       Port: game/duel_match.gd _update_towers (scoring) and _update_troops (group order).
	return null


func reach_for(group: StringName) -> float:
	match group:
		&"towers":
			return unit.structure_reach()
		&"bases":
			return maxf(base_reach, unit.current_range())
	return unit.current_range()


## Higher is better.
func score(candidate: Unit, distance: float) -> float:
	match priority:
		Priority.FIRST:
			return candidate.advancement()
		Priority.STRONGEST:
			return candidate.current_health()
	return -distance


func cycle_priority() -> void:
	priority = (priority + 1) % Priority.size() as Priority


func priority_name() -> String:
	return String(Priority.keys()[priority]).capitalize()


func has_target() -> bool:
	return is_instance_valid(target) and target.is_alive()
