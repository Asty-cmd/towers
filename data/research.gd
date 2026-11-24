@tool
class_name Research
extends Resource
## A per-match upgrade track (Income, Army, Fortify). Stored inside
## data/rules.tres. Bonuses add up per level.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var base_cost := 90
@export var cost_per_level := 70
@export_range(1, 10) var max_level := 3

@export_group("Bonuses per level")
@export var income := 0.0
@export var troop_health := 0.0
@export var troop_damage := 0.0
@export var tower_health := 0.0
@export var tower_damage := 0.0


## Price of the next level; 0 once maxed.
func cost_at(level: int) -> int:
	if level >= max_level:
		return 0
	return base_cost + level * cost_per_level


## e.g. bonus(&"tower_health", 2) == 0.4 for Fortify.
func bonus(stat: StringName, level: int) -> float:
	return float(get(stat)) * level
