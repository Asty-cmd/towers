class_name WeaponComponent
extends Node
## Attacks the TargetingComponent's target every `interval` seconds. The unit's
## damage and attack_interval (on its root) are pushed in by Unit.apply_stats.
## The "Special" fields turn it into a cannon (splash), a frost tower (slow) or
## a sapper (structure_multiplier).

signal fired(target: Unit, splash: bool)

@export var targeting: TargetingComponent
## Where shots start visually. Falls back to the unit's position.
@export var muzzle: Node3D
## Delay before the first attack (towers 0.25 s, troops 0.1 s, bases 0).
@export var initial_delay := 0.25

@export_group("Special")
## Above 0, every enemy in `splash_group` within this radius of the target is hit too.
@export var splash_radius := 0.0
@export var splash_group: StringName = &"troops"
## Above 0, hit troops slow down by this fraction (0.45 = 45 % slower).
@export_range(0.0, 1.0) var slow_strength := 0.0
@export var slow_duration := 2.0
## Damage multiplier against towers.
@export var structure_multiplier := 1.0

var damage := 10.0
var interval := 1.0
var cooldown := 0.0
var kills := 0
var damage_done := 0.0

@onready var unit: Unit = get_parent()


func _ready() -> void:
	cooldown = initial_delay


func tick(_dt: float) -> void:
	# TODO: cooldown = maxf(0.0, cooldown - dt)
	#       if cooldown > 0.0 or not targeting.has_target(): return
	#       cooldown = interval; fire(targeting.target)
	pass


func fire(_target: Unit) -> void:
	# TODO: var hits := splash_targets(target, target.global_position) if splash_radius > 0.0 else [target]
	#       for t in hits:
	#         amount = damage * (structure_multiplier if t is Tower else 1.0)
	#         damage_done += t.receive_hit(amount, unit.team); if not t.is_alive(): kills += 1
	#         if slow_strength > 0.0: t.apply_slow(slow_strength, slow_duration)
	#       fired.emit(target, splash_radius > 0.0)
	#       Port: game/duel_match.gd _tower_attack / _troop_attack.
	pass


## The primary target first, then every other living enemy in `splash_group`
## within splash_radius of `point`.
func splash_targets(primary: Unit, point: Vector3) -> Array[Unit]:
	var hits: Array[Unit] = [primary]
	for node in get_tree().get_nodes_in_group(splash_group):
		var other := node as Unit
		if other == null or other == primary or other.team == unit.team or not other.is_alive():
			continue
		if other.distance_from(point) <= splash_radius:
			hits.append(other)
	return hits
