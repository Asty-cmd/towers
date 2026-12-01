class_name Projectile
extends Area3D


const Rules = preload("res://game/duel_rules.gd")

@export var stats: Resource
var match_model: RefCounted
var target: Node3D
var modifiers: Array = []

var _aim := Vector3.ZERO
var _spent := false

@onready var _mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	area_entered.connect(_on_area_entered)

func launch(model: RefCounted, tower: Dictionary, from: Vector3, troop: Node3D, base_damage: float, shot_modifiers: Array) -> void:
	match_model = model
	stats.tower_id = tower.id
	stats.side = tower.side
	stats.damage = base_damage
	target = troop
	modifiers = shot_modifiers
	for modifier in modifiers:
		modifier.style(stats)
	global_position = from
	_aim = troop.global_position
	_style()


func _physics_process(delta: float) -> void:
	var dt: float = delta * match_model.time_scale
	if is_instance_valid(target):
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
	if not troop.is_in_group(Rules.TEAM_GROUPS[1 - stats.side]):
		return
	_spent = true
	for modifier in modifiers:
		modifier.on_hit(self, troop)
	# The source is this shot's stats: the match reads side and tower_id
	# from it to credit the tower and pay the bounty.
	troop.health.take_damage(stats.damage, stats)
	queue_free()


func _style() -> void:
	var mesh: SphereMesh = _mesh.mesh
	mesh.radius = stats.size
	mesh.height = stats.size * 2.0
	var material: StandardMaterial3D = _mesh.material_override
	material.albedo_color = stats.color
	material.emission = stats.color
