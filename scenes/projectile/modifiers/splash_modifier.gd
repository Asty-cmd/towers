extends "res://scenes/projectile/projectile_modifier.gd"
## Cannon shells burst on impact and also damage every other enemy troop within
## `radius`.

const Rules = preload("res://game/duel_rules.gd")

@export var radius := 2.0


func _init(value: float = 2.0) -> void:
	radius = value


func style(stats: Resource) -> void:
	stats.color = Color("d9874e")
	stats.size = 0.34


func on_hit(projectile: Node3D, troop: Node3D) -> void:
	var stats: Resource = projectile.stats
	var impact := troop.global_position
	var tower: Dictionary = projectile.match_model.get_tower(stats.tower_id)
	projectile.match_model.report_explosion(tower.get("position", impact), impact, stats.side)
	for other in troop.get_tree().get_nodes_in_group(Rules.TEAM_GROUPS[1 - stats.side]):
		var offset: Vector3 = other.global_position - impact
		if other != troop and Vector2(offset.x, offset.z).length() <= radius:
			other.health.take_damage(stats.damage, stats)
