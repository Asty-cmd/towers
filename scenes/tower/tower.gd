
extends Node3D
## A placed tower. The match (model) owns its stats, HP and the damage rules;
## this node runs the tower itself: its Range sphere (Area3D) notices enemy
## troops entering and leaving, it picks a target with the match's targeting
## rule, and on its own clock it fires homing projectiles carrying its
## projectile modifiers. Main only creates and removes tower nodes.

## Emitted for every shot (observer): main plays the attack sound.
signal fired(tower: Dictionary)

const Rules = preload("res://game/duel_rules.gd")
const Teams = preload("res://game/teams.gd")
const ProjectileScene = preload("res://scenes/projectile/projectile.tscn")
const ModifierFactory = preload("res://scenes/projectile/modifier_factory.gd")
## Delay before a new tower's first shot.
const FIRST_SHOT_DELAY := 0.25
## Where shots leave the tower, above its base.
const MUZZLE := Vector3(0, 1.0, 0)

var tower_id := -1
var match_model: RefCounted
## Where projectiles are added; they must outlive the tower that fired them.
var projectile_parent: Node
var cooldown := FIRST_SHOT_DELAY
## ProjectileModifiers applied to every shot, rebuilt when kind/level change.
var modifiers: Array = []
## Enemy troop nodes currently inside the Range sphere. Untyped: entries can
## be freed between physics frames and are pruned when targeting.
var enemies_in_range: Array = []

var _kind := ""
var _side := -1
var _level := 0
var _selected := false
var _last_data: Dictionary = {}
var _details: Node3D
var _selection: Node3D
var _bar_back: MeshInstance3D
var _bar_fill: MeshInstance3D
var _bar_fill_mesh: QuadMesh
const BAR_SIZE := Vector2(1.35, 0.12)

@onready var body: MeshInstance3D = $MeshInstance3D
@onready var range_area: Area3D = $Range
@onready var range_shape: CollisionShape3D = $Range/CollisionShape3D

## Connects this node to its match record. Called by main after add_child.
func setup(model: RefCounted, data: Dictionary, shots_parent: Node) -> void:
	match_model = model
	tower_id = data.id
	projectile_parent = shots_parent
	sync(data)

func _ready() -> void:
	range_area.area_entered.connect(_on_range_entered)
	range_area.area_exited.connect(_on_range_exited)
	body.material_override = _material(Color("252525"))
	_details = Node3D.new()
	add_child(_details)
	_selection = Node3D.new()
	add_child(_selection)
	var accent := Color("7996b0")
	for x in [-0.78, 0.78]:
		_box(_selection, Vector3(0.075, 0.035, 1.6), Vector3(x, -1.45, 0), accent, true)
	for z in [-0.78, 0.78]:
		_box(_selection, Vector3(1.6, 0.035, 0.075), Vector3(0, -1.45, z), accent, true)
	_selection.hide()
	_bar_back = _health_bar(BAR_SIZE, Color("252525"))
	_bar_fill_mesh = QuadMesh.new()
	_bar_fill_mesh.size = BAR_SIZE
	_bar_fill = _health_bar_mesh(_bar_fill_mesh, Color("a4b398"))
	_bar_back.hide()
	_bar_fill.hide()

func _process(_delta: float) -> void:
	if match_model == null: return
	var data: Dictionary = match_model.get_tower(tower_id)
	if not data.is_empty(): sync(data)

func _physics_process(delta: float) -> void:
	if match_model == null or _last_data.is_empty() or not match_model.combat_active(): return
	cooldown = maxf(0.0, cooldown - delta * match_model.time_scale)
	if cooldown > 0.0: return
	var target := pick_target()
	if target == null: return
	cooldown = Rules.tower_stats(_kind, _level).interval
	_fire(target)

## The enemy troop in range the match's targeting rule likes best, or null.
func pick_target() -> Node3D:
	var best: Node3D = null
	var best_score := -INF
	var live: Array = []
	for troop in enemies_in_range:
		if not Teams.is_enemy(troop, Teams.TROOPS, _side): continue
		live.append(troop)
		var record: Dictionary = match_model.get_troop(troop.troop_id)
		if record.is_empty() or record.hp <= 0: continue
		var score: float = match_model.target_score(_last_data, record)
		if score > best_score:
			best_score = score
			best = troop
	enemies_in_range = live
	return best

func _fire(target: Node3D) -> void:
	var projectile := ProjectileScene.instantiate()
	projectile_parent.add_child(projectile)
	projectile.launch(match_model, _last_data, global_position + MUZZLE, target, match_model.tower_damage(_last_data), modifiers)
	fired.emit(_last_data)

func _on_range_entered(area: Area3D) -> void:
	var troop := area.get_parent()
	if Teams.is_enemy(troop, Teams.TROOPS, _side) and not enemies_in_range.has(troop):
		enemies_in_range.append(troop)

func _on_range_exited(area: Area3D) -> void:
	enemies_in_range.erase(area.get_parent())

func sync(data: Dictionary) -> void:
	_last_data = data
	position = data.get("position", position)
	var kind: String = data.get("kind", "sentry")
	var side: int = data.get("side", 0)
	var level: int = data.get("level", 1)
	if kind != _kind or side != _side or level != _level:
		_kind = kind
		_side = side
		_level = level
		Teams.join(self, Teams.TOWERS, side)
		var stats: Dictionary = Rules.tower_stats(kind, level)
		range_shape.shape.radius = stats.range
		modifiers = ModifierFactory.for_tower(stats)
		_rebuild_details()
	var hp: float = data.get("hp", 1.0)
	var maximum: float = maxf(1.0, data.get("max_hp", hp))
	var ratio := clampf(hp / maximum, 0.0, 1.0)
	_bar_fill_mesh.size.x = BAR_SIZE.x * ratio
	_bar_fill.position.x = -((BAR_SIZE.x - _bar_fill_mesh.size.x) * 0.5)
	_bar_fill.material_override.albedo_color = Color("a9bba0") if ratio > 0.35 else Color("b58278")
	_bar_back.visible = hp < maximum or _selected
	_bar_fill.visible = _bar_back.visible

func set_selected(value: bool) -> void:
	_selected = value
	if is_instance_valid(_selection):
		_selection.visible = value
	if not _last_data.is_empty():
		sync(_last_data)

func _rebuild_details() -> void:
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	var team := Color("748da7") if _side == 0 else Color("a77772")
	var dimensions := Vector3(1, 3, 1)
	match _kind:
		"cannon": dimensions = Vector3(1.3, 2.65, 1.3)
		"frost": dimensions = Vector3(0.82, 3.3, 0.82)
		"sniper": dimensions = Vector3(0.8, 3.6, 0.8)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	body.mesh = mesh
	body.position.y = (dimensions.y - 3.0) * 0.5
	_box(_details, Vector3(dimensions.x + 0.025, 0.18, dimensions.z + 0.025), Vector3(0, 0.75, 0), team)
	for rank in range(_level):
		_box(_details, Vector3(0.16, 0.08, 0.035), Vector3(-0.26 + rank * 0.26, -0.9, dimensions.z * 0.5 + 0.02), Color("b1b1ac"))
	var direction := 1.0 if _side == 0 else -1.0
	match _kind:
		"cannon":
			_box(_details, Vector3(0.8, 0.4, 0.4), Vector3(direction * 0.7, 0.75, 0), Color("303030"))
		"frost":
			_box(_details, Vector3(1.05, 0.14, 1.05), Vector3(0, 1.2, 0), Color("818d96"))
			_box(_details, Vector3(0.45, 0.24, 0.45), Vector3(0, 1.9, 0), Color("5d6d76"))
		"sniper":
			_box(_details, Vector3(1.3, 0.18, 0.2), Vector3(direction * 0.7, 1.65, 0), Color("303030"))
	_bar_back.position = Vector3(0, dimensions.y - 1.0, 0)
	_bar_fill.position = _bar_back.position + Vector3(0, 0.005, 0.025)

func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

func _box(parent: Node3D, dimensions: Vector3, offset: Vector3, color: Color, unshaded: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.position = offset
	instance.material_override = _material(color, unshaded)
	parent.add_child(instance)
	return instance

func _health_bar(dimensions: Vector2, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	var material := _material(color, true)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	instance.material_override = material
	add_child(instance)
	return instance

func _health_bar_mesh(mesh: QuadMesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := _material(color, true)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	instance.material_override = material
	add_child(instance)
	return instance
