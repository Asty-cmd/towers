class_name HealthBar3D
extends Node3D
## A billboard health bar that listens to a HealthComponent (observer). Place
## it where the bar should float; it draws a dark backing quad and a fill quad
## that shrinks toward the left as health drops. Hidden at full health unless
## always_show is set (towers set it while selected).

## The HealthComponent to show. Untyped so headless runs without the editor
## class cache can load scenes that use it.
@export var health: Node:
	set(value):
		if health and health.health_changed.is_connected(_on_health_changed):
			health.health_changed.disconnect(_on_health_changed)
		health = value
		if health:
			health.health_changed.connect(_on_health_changed)
		_refresh()
@export var size := Vector2(1.0, 0.1)
@export var back_color := Color("252525")
@export var fill_color := Color("9eb093")
## Fill colour used at or below low_threshold (set low_threshold to 0 to never use it).
@export var low_color := Color("b58278")
@export_range(0.0, 1.0) var low_threshold := 0.0
@export var always_show := false:
	set(value):
		always_show = value
		_refresh()

var _back: MeshInstance3D
var _fill: MeshInstance3D
var _fill_mesh: QuadMesh

func _ready() -> void:
	_refresh()

## Fraction of the bar that is filled, from 0 to 1.
func shown_ratio() -> float:
	return health.ratio() if health else 1.0

func _on_health_changed(_health: float, _max_health: float) -> void:
	_refresh()

func _refresh() -> void:
	if _fill == null: _build()
	# Size and colours are reapplied every time: when a scene loads, `health`
	# may be assigned (and refresh) before these exports are.
	_back.mesh.size = size
	_back.material_override.albedo_color = back_color
	var ratio := shown_ratio()
	_fill_mesh.size = Vector2(size.x * ratio, size.y)
	_fill.position.x = -(size.x - _fill_mesh.size.x) * 0.5
	_fill.material_override.albedo_color = low_color if ratio <= low_threshold else fill_color
	visible = always_show or ratio < 1.0

## Creates the two quads on first use, so the bar also works when it is
## configured from code before entering the tree.
func _build() -> void:
	_back = _quad(size, back_color, 0)
	_fill_mesh = QuadMesh.new()
	_fill_mesh.size = size
	_fill = _quad(size, fill_color, 1)
	_fill.mesh = _fill_mesh
	_fill.position = Vector3(0, 0.005, 0.025)

func _quad(dimensions: Vector2, color: Color, priority: int) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	material.render_priority = priority
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
