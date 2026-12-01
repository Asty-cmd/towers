extends CharacterBody3D
## Shared troop behavior. Each troop scene defines its own visuals and hitbox.
## The match record is synced here; main sets it when spawning the troop.

const Teams = preload("res://game/teams.gd")

@onready var team_color_mesh: MeshInstance3D = $Color
@onready var direction_box: MeshInstance3D = get_node_or_null("Box")

var _box_start_position: Vector3
var _box_start_rotation: Vector3

var troop_id := -1
var _side := -1

var _bar_back: MeshInstance3D
var _bar_fill: MeshInstance3D
var _bar_fill_mesh: QuadMesh

const BAR_SIZE := Vector2(0.95, 0.10)
const TEAM_COLORS := {
	0: Color("809ab5"),
	1: Color("b3827c"),
}

func _ready() -> void:
	if direction_box != null:
		_box_start_position = direction_box.position
		_box_start_rotation = direction_box.rotation

	_bar_back = _health_bar(BAR_SIZE, Color("252525"))

	_bar_fill_mesh = QuadMesh.new()
	_bar_fill_mesh.size = BAR_SIZE
	_bar_fill = _health_bar_mesh(_bar_fill_mesh, Color("9eb093"))
	_bar_fill.position.z = 0.02

	_bar_back.hide()
	_bar_fill.hide()

func sync(data: Dictionary) -> void:
	troop_id = data.get("id", troop_id)
	position = data.get("position", position)

	var side: int = data.get("side", 0)

	if side != _side:
		_side = side
		Teams.join(self, Teams.TROOPS, side)
		_update_team_color()

	# Keep the main model and team-color mesh in their scene-defined positions.
	# Move and rotate only the directional Box.
	if direction_box != null:
		if side == 1:
			direction_box.position = Vector3(
				-_box_start_position.x,
				_box_start_position.y,
				-_box_start_position.z
			)
			direction_box.rotation = _box_start_rotation + Vector3(0.0, PI, 0.0)
		else:
			direction_box.position = _box_start_position
			direction_box.rotation = _box_start_rotation

	var hp: float = data.get("hp", 1.0)
	var maximum: float = maxf(1.0, data.get("max_hp", hp))
	var ratio := clampf(hp / maximum, 0.0, 1.0)

	var fill_width := BAR_SIZE.x * ratio
	_bar_fill_mesh.size = Vector2(fill_width, BAR_SIZE.y)
	_bar_fill.position.x = -(BAR_SIZE.x - fill_width) * 0.5

	_bar_back.visible = hp < maximum
	_bar_fill.visible = _bar_back.visible


func _update_team_color() -> void:
	var color: Color = TEAM_COLORS.get(_side, Color.WHITE)

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	team_color_mesh.material_override = material


func _health_bar(dimensions: Vector2, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.material_override = _health_bar_material(color)
	add_child(instance)
	return instance


func _health_bar_mesh(mesh: QuadMesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _health_bar_material(color)
	add_child(instance)
	return instance


func _health_bar_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	return material
