class_name Projectile
extends Area3D
## A homing tower shot (midpoint report: "ProjectileObject"). It flies toward
## its target troop, re-aiming every physics frame, and damages the first enemy
## troop hitbox it touches by calling that troop's HealthComponent directly
## (splash shots also damage enemy troops around the impact). Everything the shot carries is in
## its own `stats` resource (ProjectileStats, Local To Scene in
## projectile.tscn, so each instance has a private copy): the tower fills in
## its values and ProjectileModifiers edit it when the tower fires.

const Teams = preload("res://game/teams.gd")

## Seconds before an unspent projectile removes itself.
const LIFETIME := 3.0

## This shot's ProjectileStats (typed as Resource so headless runs without the
## editor class cache can load the scene).
@export var stats: Resource
var match_model: RefCounted
var target: Node3D

var _aim := Vector3.ZERO
var _life := LIFETIME
var _spent := false

@onready var _mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## Called by the tower right after adding the projectile to the scene.
func launch(model: RefCounted, tower: Dictionary, from: Vector3, troop: Node3D, base_damage: float, modifiers: Array) -> void:
	match_model = model
	stats.tower_id = tower.id
	stats.side = tower.side
	stats.damage = base_damage
	target = troop
	for modifier in modifiers:
		modifier.apply(stats)
	global_position = from
	_aim = troop.global_position
	_style()


func _physics_process(delta: float) -> void:
	if match_model == null:
		return
	var dt: float = delta * match_model.time_scale
	if dt <= 0.0:
		return # paused: hold position
	_life -= dt
	if _life <= 0.0 or match_model.phase == "ended":
		queue_free()
		return
	if is_instance_valid(target) and target.is_inside_tree():
		_aim = target.global_position
	var to_aim := _aim - global_position
	var stride: float = stats.speed * dt
	if to_aim.length() <= stride:
		global_position = _aim
		if not is_instance_valid(target):
			queue_free() # the target died before impact; the shot fizzles
		return
	global_position += to_aim.normalized() * stride


func _on_area_entered(area: Area3D) -> void:
	if _spent:
		return
	var troop := area.get_parent()
	if not _can_hurt(troop):
		return
	_spent = true
	var victims: Array = [troop]
	if stats.splash_radius > 0.0:
		var impact: Vector3 = troop.global_position
		var tower: Dictionary = match_model.get_tower(stats.tower_id)
		match_model.report_explosion(tower.get("position", impact), impact, stats.side)
		victims = get_tree().get_nodes_in_group(Teams.TROOPS).filter(func(other: Node) -> bool:
			return _can_hurt(other) and _flat_distance(other.global_position, impact) <= stats.splash_radius)
	for victim in victims:
		if stats.slow > 0.0:
			victim.apply_slow(stats.slow, stats.slow_time)
		# The source is this shot's stats: the match reads side and tower_id
		# from it to credit the tower and pay the bounty.
		victim.health.take_damage(stats.damage, stats)
	queue_free()


## An enemy troop that is still alive (one that just died may still be on
## screen this frame) during the battle.
func _can_hurt(troop: Node) -> bool:
	return match_model.phase == "battle" and Teams.is_enemy(troop, Teams.TROOPS, stats.side) \
		and troop.is_on_lane() and not troop.health.is_dead()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _style() -> void:
	# The mesh and material come from projectile.tscn (Local To Scene, so
	# each shot has its own copies to size and colour).
	var mesh: SphereMesh = _mesh.mesh
	mesh.radius = stats.size
	mesh.height = stats.size * 2.0
	var material: StandardMaterial3D = _mesh.material_override
	material.albedo_color = stats.color
	material.emission = stats.color
