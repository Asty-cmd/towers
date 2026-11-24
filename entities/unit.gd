@tool
class_name Unit
extends Node3D
## Base of everything that fights: towers, troops and bases.
## A unit's stats are set right here on the scene root in the inspector; its
## behaviour lives in the child components, which tick() runs in tree order
## (Targeting -> Weapon -> Mover). A unit's id is its scene file name.

signal died(unit: Unit, killer_team: int)
signal damaged(unit: Unit, amount: float, source_team: int)
signal fired(unit: Unit, target: Unit, splash: bool)

@export_enum("Blue", "Red") var team := 0:
	set(value):
		team = value
		_apply_team_tint()
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export var cost := 10

@export_group("Combat")
@export var max_health := 100.0
@export var damage := 10.0
@export var attack_interval := 1.0
@export var attack_range := 5.0
## Body radius, used for picking and splash checks.
@export var hit_radius := 0.5

@export_group("Look")
## [Blue, Red]. Meshes in the "team_tint" group get their team's material
## (live in the editor when you change `team`).
@export var team_materials: Array[Material] = []:
	set(value):
		team_materials = value
		_apply_team_tint()

@export_group("Components")
@export var health: HealthComponent
@export var targeting: TargetingComponent
@export var weapon: WeaponComponent

## Unique per match; actions refer to units by this number.
var unit_id := 0


func _ready() -> void:
	_apply_team_tint()
	if Engine.is_editor_hint():
		return
	# TODO: health.died -> died.emit(self, source_team); health.damaged -> damaged.emit(self, amount, source_team)
	#       weapon.fired -> fired.emit(self, target, splash)


## Advances every component one simulation step, in tree order. Only Match calls this.
func tick(dt: float) -> void:
	for child in get_children():
		if child.has_method(&"tick"):
			child.tick(dt)


## Which kind of unit this is: its scene file name (cannon.tscn -> &"cannon").
func kind() -> StringName:
	return StringName(scene_file_path.get_file().get_basename())


## Pushes the stats above (plus research bonuses) into the components.
## Towers override it to add their level.
func apply_stats(_health_bonus := 0.0, _damage_bonus := 0.0) -> void:
	# TODO: health.set_max_keep_damage(max_health * (1 + health_bonus))
	#       weapon.damage = damage * (1 + damage_bonus); weapon.interval = attack_interval
	pass


## Returns the damage actually dealt.
func receive_hit(amount: float, source_team: int) -> float:
	return health.apply_damage(amount, source_team) if health else 0.0


## Frost hits call this; only troops can be slowed.
func apply_slow(_strength: float, _duration: float) -> void:
	pass


func is_alive() -> bool:
	return health != null and health.is_alive()


func current_health() -> float:
	return health.current if health else 0.0


## How far along its lane this unit is (the "First" targeting priority). Only troops move.
func advancement() -> float:
	return 0.0


## Attack range right now (towers grow it with level).
func current_range() -> float:
	return attack_range


## Reach against towers and bases, which are bulky. Troops override it.
func structure_reach() -> float:
	return current_range()


## XZ distance from `point` to this unit. Bases override it (they are walls).
func distance_from(point: Vector3) -> float:
	return Vector2(global_position.x - point.x, global_position.z - point.z).length()


## Symmetric reach between two units, so walls work whichever side asks.
static func reach_between(a: Unit, b: Unit) -> float:
	return minf(a.distance_from(b.global_position), b.distance_from(a.global_position))


func _apply_team_tint() -> void:
	if team < 0 or team >= team_materials.size() or not is_inside_tree():
		return
	for node in find_children("*", "MeshInstance3D", true, false):
		if node.is_in_group(&"team_tint"):
			node.material_override = team_materials[team]
