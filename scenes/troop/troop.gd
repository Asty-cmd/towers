extends CharacterBody3D
## A troop runs itself; the match calls tick() each step. Each tick it:
##   1. Waits at its base until the lane's spawn cell is free.
##   2. Attacks the nearest enemy tower within `tower_reach` (sappers only),
##      else the first enemy troop within `reach` cells ahead.
##   3. Attacks the enemy base once it is within reach.
##   4. Otherwise steps into the next free cell, sliding between cell centres.

## Emitted for each blow at an enemy troop or tower (main shows the shot).
signal attacked(troop: Node3D, at: Vector3)
## Emitted for each blow at the enemy base; the match lowers its health.
signal attacked_base(troop: Node3D, amount: float)

const Rules = preload("res://game/duel_rules.gd")
const FIRST_ATTACK_DELAY := 0.1
const TEAM_COLORS := [Color("809ab5"), Color("b3827c")]

## Attacks enemy towers, before troops (set on the Sapper scene).
@export var attacks_towers := false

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
## func(side, position, reach) -> the nearest enemy tower node or null. The
## match sets it.
var find_tower: Callable
var tower_reach := 0.0
var tower_damage := 0.0

## 0..1 through the current step between two cell centres (1 = standing).
var _step := 1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO

@onready var body: MeshInstance3D = $MeshInstance3D
@onready var hitbox: Area3D = $Hitbox
@onready var health: Node = $Health
@onready var health_bar: Node3D = $HealthBar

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
	tower_reach = stats.structure_range
	tower_damage = damage * stats.tower_mult
	health.reset(stats.hp * multiplier, stats.hp * multiplier)
	_apply_team()
	position = lane.points[lane.base_index(side)]
	_set_on_lane(false)
	_enter_lane()

func tick(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	slow_time = maxf(0.0, slow_time - dt)
	if cell_index < 0:
		_enter_lane()
		return
	if _step < 1.0:
		_walk(dt)
		return
	var tower: Node3D = find_tower.call(side, position, tower_reach) if attacks_towers else null
	if tower != null:
		_hit(tower, tower_damage)
		return
	var enemy: Node3D = lane.enemy_ahead(side, cell_index, reach)
	if enemy != null:
		_hit(enemy, damage)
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

func _hit(target: Node3D, amount: float) -> void:
	if cooldown > 0.0: return
	cooldown = attack_interval
	attacked.emit(self, target.position)
	target.health.take_damage(amount, {"side": side})

## A frost hit: movement drops by `amount` (0.45 = 45% slower) for `seconds`.
func apply_slow(amount: float, seconds: float) -> void:
	slow_time = seconds
	slow_factor = 1.0 - amount

## How far the troop has come from its own base, in cells (fractional while
## walking). Towers use it for First targeting.
func progress() -> float:
	return lane.steps_from_base(side, cell_index) - (1.0 - _step)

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

## A troop waiting at its base is hidden, has its hitbox off and is not in its
## team group, so nothing can sense, target or hit it until it enters the lane.
func _set_on_lane(value: bool) -> void:
	visible = value
	hitbox.set_deferred("monitorable", value)
	if value: add_to_group(Rules.TEAM_GROUPS[side])

func _apply_team() -> void:
	var band := StandardMaterial3D.new()
	band.albedo_color = TEAM_COLORS[side]
	$Color.material_override = band
	if side == 1 and has_node("Box"):
		$Box.position = Vector3(-$Box.position.x, $Box.position.y, -$Box.position.z)
		$Box.rotation.y += PI
