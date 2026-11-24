@tool
class_name Tower
extends Unit
## A tower. Each kind is an inherited scene of tower_base.tscn with its own
## Model and stats. Stats grow per level with the factors below.

signal level_changed(level: int)

@export_group("Upgrades")
@export_range(1, 10) var max_level := 3
@export var health_growth := 1.45
@export var damage_growth := 1.5
@export var range_growth := 0.7
@export var interval_growth := 0.94
## Cost to reach level 2, 3, ... as a fraction of the build cost.
@export var upgrade_cost_factors: Array[float] = [0.8, 1.3]

var level := 1
var cell := Vector2i.ZERO
## Total money spent on this tower (build plus upgrades); selling refunds part of it.
var invested := 0

@onready var _level_pips: Node3D = get_node_or_null(^"Model/LevelPips")


## Called by Match when the tower is built or taken over from the level.
func setup(_team: int, _cell: Vector2i, _health_bonus: float, _damage_bonus: float) -> void:
	# TODO: team = team; cell = cell; level = 1; invested = cost
	#       health.reset(max_health * (1 + health_bonus)); apply_stats(health_bonus, damage_bonus)
	#       red towers face the other way: rotation.y = PI
	pass


func apply_stats(_health_bonus := 0.0, _damage_bonus := 0.0) -> void:
	# TODO: var stats := stats_at(level)
	#       health.set_max_keep_damage(stats.health * (1 + health_bonus))
	#       weapon.damage = stats.damage * (1 + damage_bonus); weapon.interval = stats.attack_interval
	#       _show_level()
	pass


func stats_at(at_level: int) -> Dictionary:
	var rank := clampi(at_level, 1, max_level)
	return {
		"level": rank,
		"health": max_health * pow(health_growth, rank - 1),
		"damage": damage * pow(damage_growth, rank - 1),
		"attack_range": attack_range + (rank - 1) * range_growth,
		"attack_interval": attack_interval * pow(interval_growth, rank - 1),
	}


## Price of the next level; 0 once maxed.
func upgrade_cost() -> int:
	if level >= max_level or upgrade_cost_factors.is_empty():
		return 0
	var factor: float = upgrade_cost_factors[clampi(level - 1, 0, upgrade_cost_factors.size() - 1)]
	return roundi(cost * factor)


func can_upgrade() -> bool:
	return level < max_level


func sell_value(refund: float) -> int:
	return floori(invested * refund)


func current_range() -> float:
	return stats_at(level).attack_range


func _show_level() -> void:
	# TODO: show the first `level` children of Model/LevelPips, hide the rest; level_changed.emit(level)
	pass
