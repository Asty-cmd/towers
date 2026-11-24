class_name HealthComponent
extends Node
## Hit points of a unit. The unit's max_health (on its root) is pushed in by
## Unit.apply_stats; views (health bars, HUD) only listen to the signals.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source_team: int)
## Emitted exactly once, when health first reaches zero.
signal died(source_team: int)

var max_health := 100.0
var current := 100.0


func reset(maximum: float) -> void:
	max_health = maximum
	current = maximum
	health_changed.emit(current, max_health)


## Returns the damage actually absorbed (never more than the remaining health).
func apply_damage(_amount: float, _source_team: int = Team.NONE) -> float:
	# TODO: ignore when already dead; dealt = minf(current, amount); current -= amount
	#       emit damaged(dealt, source_team) and health_changed; emit died once at <= 0
	#       Port: game/duel_match.gd _damage_troop / _damage_tower.
	return 0.0


## Changes the maximum while keeping the damage already taken
## (tower upgrades and Fortify research).
func set_max_keep_damage(_maximum: float) -> void:
	# TODO: current += maximum - max_health; max_health = maximum; emit health_changed
	pass


func is_alive() -> bool:
	return current > 0.0


func ratio() -> float:
	return current / max_health if max_health > 0.0 else 0.0
