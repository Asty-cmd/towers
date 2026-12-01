extends CharacterBody3D
## Keeps the original cube troop appearance; the match moves troops along the
## board's lane and main copies each record here. The Hitbox (Area3D) is what
## tower Range spheres sense and what projectiles collide with; group
## membership (game/teams.gd) tells them which side this troop fights for.
const Teams = preload("res://game/teams.gd")

## The match record this node shows (main sets it when spawning the node).
var troop_id := -1
var _kind := ""
var _side := -1
var _details: Node3D
var _bar_back: MeshInstance3D
var _bar_fill: MeshInstance3D
var _bar_fill_mesh: QuadMesh
const BAR_SIZE := Vector2(0.95, 0.10)

@onready var body: MeshInstance3D = $MeshInstance3D
@onready var hitbox_shape: CollisionShape3D = $Hitbox/CollisionShape3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	body.material_override = _material(Color("292929"))
	_details = Node3D.new()
	add_child(_details)
	_bar_back = _health_bar(BAR_SIZE, Color("252525"))
	_bar_fill_mesh = QuadMesh.new()
	_bar_fill_mesh.size = BAR_SIZE
	_bar_fill = _health_bar_mesh(_bar_fill_mesh, Color("9eb093"))
	_bar_back.hide()
	_bar_fill.hide()

func sync(data: Dictionary) -> void:
	troop_id = data.get("id", troop_id)
	position = data.get("position", position)
	var kind: String = data.get("kind", "soldier")
	var side: int = data.get("side", 0)
	if kind != _kind or side != _side:
		_kind = kind
		_side = side
		Teams.join(self, Teams.TROOPS, side)
		_rebuild_details()
	var hp: float = data.get("hp", 1.0)
	var maximum: float = maxf(1.0, data.get("max_hp", hp))
	var ratio := clampf(hp / maximum, 0.0, 1.0)
	_bar_fill_mesh.size.x = BAR_SIZE.x * ratio
	_bar_fill.position.x = -((BAR_SIZE.x - _bar_fill_mesh.size.x) * 0.5)
	_bar_back.visible = hp < maximum
	_bar_fill.visible = _bar_back.visible

func _rebuild_details() -> void:
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	var dimensions := Vector3.ONE
	match _kind:
		"runner": dimensions = Vector3(0.7, 0.8, 0.7)
		"hulk": dimensions = Vector3(1.45, 1.6, 1.45)
		"sapper": dimensions = Vector3(0.9, 1.1, 1.0)
		"ranger": dimensions = Vector3(0.8, 1.1, 0.8)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	body.mesh = mesh
	body.position.y = (dimensions.y - 1.0) * 0.5
	hitbox_shape.shape.size = dimensions
	hitbox_shape.position = body.position
	var team := Color("809ab5") if _side == 0 else Color("b3827c")
	_box(_details, Vector3(dimensions.x + 0.025, 0.15, dimensions.z + 0.025), Vector3(0, dimensions.y - 0.68, 0), team)
	var direction := 1.0 if _side == 0 else -1.0
	match _kind:
		"hulk":
			_box(_details, Vector3(0.18, 0.8, 1.0), Vector3(direction * 0.77, 0.25, 0), Color("3c3c3c"))
		"sapper":
			_box(_details, Vector3(0.28, 0.55, 0.8), Vector3(-direction * 0.58, 0.12, 0), Color("77736a"))
		"ranger":
			_box(_details, Vector3(0.75, 0.12, 0.15), Vector3(direction * 0.55, 0.15, 0), Color("373737"))
	_bar_back.position = Vector3(0, dimensions.y + 0.08, 0)
	_bar_fill.position = _bar_back.position + Vector3(0, 0, 0.025)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material

func _box(parent: Node3D, dimensions: Vector3, offset: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.position = offset
	instance.material_override = _material(color)
	parent.add_child(instance)

func _health_bar(dimensions: Vector2, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	var material := _material(color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	instance.material_override = material
	add_child(instance)
	return instance

func _health_bar_mesh(mesh: QuadMesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := _material(color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	instance.material_override = material
	add_child(instance)
	return instance
