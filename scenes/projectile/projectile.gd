class_name Projectile
extends Area3D
## A homing tower shot (midpoint report: "ProjectileObject"). It flies toward
## its target troop, re-aiming every physics frame, and delivers its payload to
## the first enemy troop hitbox it touches. Everything the shot carries is in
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
	if not Teams.is_enemy(troop, Teams.TROOPS, stats.side):
		return
	# A troop the match already removed may still be on screen this frame.
	if not match_model.apply_hit(troop.troop_id, stats):
		return
	_spent = true
	queue_free()


func _style() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = stats.size
	mesh.height = stats.size * 2.0
	_mesh.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = stats.color
	material.emission_enabled = true
	material.emission = stats.color
	material.emission_energy_multiplier = 0.6
	_mesh.material_override = material
