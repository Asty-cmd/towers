extends CharacterBody3D
## A troop runs itself. The match only owns the lane queue (game/lane.gd), one
## troop per cell, and calls tick() each match step; everything a troop does
## happens here:
##   1. Waiting at its base until the lane's spawn cell is free.
##   2. Attacking the first enemy troop within `reach` cells ahead of it
##      (allies in between do not block ranged troops). Troops never attack
##      towers.
##   3. Attacking the enemy base once it is within reach.
##   4. Otherwise stepping into the next cell if it is free (an ally or enemy
##      there makes it wait), sliding smoothly between the two cell centres.
## Its HP lives in its Health child (HealthComponent); the match listens to it
## for the bounty, and the HealthBar child shows it. The Hitbox (Area3D) is
## what tower Range spheres sense and projectiles collide with.
## Signals point up to the match, so the troop never holds a reference to it.

## Emitted for each blow at an enemy troop (main shows the shot).
signal attacked(troop: Node3D, at: Vector3)
## Emitted for each blow at the enemy base; the match lowers its health.
signal attacked_base(troop: Node3D, amount: float)

const Rules = preload("res://game/duel_rules.gd")
const Teams = preload("res://game/teams.gd")
## Delay before a new troop's first blow.
const FIRST_ATTACK_DELAY := 0.1

var id := -1
var side := -1
var kind := ""
var damage := 0.0
## Units per second.
var speed := 1.0
var attack_interval := 1.0
## How many cells ahead the troop can hit (at least 1).
var reach := 1
var cooldown := FIRST_ATTACK_DELAY
var slow_time := 0.0
var slow_factor := 1.0
## The lane cell the troop holds, or -1 while it waits at its base. While
## walking it already holds the cell it is walking into.
var cell_index := -1
var lane: RefCounted

## 0..1 through the current step between two cell centres (1 = standing).
var _step := 1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO

## This kind's body mesh in Model (set by setup).
var body: MeshInstance3D

@onready var models: Node3D = $Model
@onready var hitbox: Area3D = $Hitbox
@onready var health: Node = $Health
@onready var health_bar: Node3D = $HealthBar

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0

## Called by the match right after adding the troop to the scene.
## `multiplier` is the side's Army research bonus.
func setup(troop_lane: RefCounted, troop_id: int, troop_side: int, troop_kind: String, multiplier: float = 1.0) -> void:
	lane = troop_lane
	id = troop_id
	side = troop_side
	kind = troop_kind
	var stats: Dictionary = Rules.troop_stats(kind)
	damage = stats.damage * multiplier
	speed = stats.speed
	attack_interval = stats.interval
	reach = maxi(1, int(stats.range / lane.cell_length))
	health.reset(stats.hp * multiplier, stats.hp * multiplier)
	Teams.join(self, Teams.TROOPS, side)
	_show_model()
	position = lane.points[lane.base_index(side)]
	_set_on_lane(false)
	_enter_lane()

## One match step. Order: count down timers, finish a step in progress, then
## attack what is ahead, or the base, or walk on.
func tick(dt: float) -> void:
	if health.is_dead(): return
	cooldown = maxf(0.0, cooldown - dt)
	slow_time = maxf(0.0, slow_time - dt)
	if cell_index < 0:
		_enter_lane()
		return
	if _step < 1.0:
		_walk(dt)
		return
	var enemy: Node3D = lane.enemy_ahead(side, cell_index, reach)
	if enemy != null:
		if cooldown <= 0.0:
			cooldown = attack_interval
			attacked.emit(self, enemy.position)
			enemy.health.take_damage(damage, {"side": side})
		return
	if lane.steps_to_enemy_base(side, cell_index) <= reach:
		if cooldown <= 0.0:
			cooldown = attack_interval
			attacked_base.emit(self, damage)
		return
	var next: int = cell_index + lane.direction(side)
	if lane.move(self, cell_index, next):
		cell_index = next
		_from = position
		_to = lane.points[next]
		_step = 0.0
		_walk(dt)

## A frost hit: movement drops by `amount` (0.45 = 45% slower) for `seconds`.
func apply_slow(amount: float, seconds: float) -> void:
	slow_time = seconds
	slow_factor = 1.0 - amount

## True once the troop has left its base and stands on the lane.
func is_on_lane() -> bool:
	return cell_index >= 0

## How far the troop has come from its own base, in cells (fractional while
## walking). Towers use it for First targeting.
func progress() -> float:
	if cell_index < 0: return -1.0
	return lane.steps_from_base(side, cell_index) - (1.0 - _step)

## What the HUD shows when the troop is hovered or clicked.
func info() -> Dictionary:
	return {"id": id, "side": side, "kind": kind, "position": position, "hp": health.health, "max_hp": health.max_health, "damage": damage}

## Puts the troop straight into the free lane cell `index`, standing (used
## when it leaves its base, and by tests).
func put_on_lane(index: int) -> bool:
	lane.remove(self)
	if not lane.place(self, index): return false
	cell_index = index
	position = lane.points[index]
	_step = 1.0
	_set_on_lane(true)
	return true

func _enter_lane() -> void:
	put_on_lane(lane.spawn_index(side))

func _walk(dt: float) -> void:
	var rate := speed * (slow_factor if slow_time > 0.0 else 1.0)
	_step = minf(1.0, _step + rate * dt / lane.cell_length)
	position = _from.lerp(_to, _step)

## Troops waiting at their base are hidden and cannot be sensed or hit.
func _set_on_lane(value: bool) -> void:
	visible = value
	hitbox.set_deferred("monitorable", value)

## Shows this kind's model from troop.tscn, faces it toward the enemy, tints
## its band with the team colour and switches on its hitbox shape.
func _show_model() -> void:
	for child in models.get_children(): child.visible = child.name == kind
	var shown: Node3D = models.get_node(kind)
	body = shown.get_node("Body")
	models.rotation.y = 0.0 if side == 0 else PI
	var band: MeshInstance3D = shown.get_node("Band")
	band.material_override.albedo_color = Color("809ab5") if side == 0 else Color("b3827c")
	# Each kind has its own hitbox shape in troop.tscn; only this kind's is on.
	for shape in hitbox.get_children():
		shape.set_deferred("disabled", shape.name != kind)
	health_bar.position = Vector3(0, body.mesh.size.y + 0.08, 0)
