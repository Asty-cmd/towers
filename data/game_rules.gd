@tool
class_name GameRules
extends Resource
## Every tunable number of a duel except unit stats, in one file:
## data/rules.tres. Unit stats (cost, health, damage...) live on the root node
## of each unit scene. Research tracks and difficulties are stored inside this
## file; expand them in the inspector to edit.

@export_group("Catalog")
## Build panel order. Hotkeys 1-4 follow it.
@export var towers: Array[PackedScene] = []
## Build panel order. Hotkeys 5-9 follow it.
@export var troops: Array[PackedScene] = []
@export var research: Array[Research] = []
@export var difficulties: Array[Difficulty] = []

@export_group("Economy")
@export var starting_money := 500.0
@export var base_income := 8.0
@export var money_cap := 9999.0
@export_range(0.0, 1.0) var sell_refund := 0.7
## Money earned per point of damage dealt to enemy towers.
@export var tower_damage_reward := 0.025
## Fraction of a tower's cost paid to whoever destroys it.
@export_range(0.0, 1.0) var tower_kill_reward := 0.2

@export_group("Match")
@export var base_health := 500.0
@export var prep_time := 25.0
## Battle seconds after which tower building closes (sudden death).
@export var sudden_death_time := 600.0
@export var tower_limit := 18
@export var troop_limit := 60
## Longest simulation step, so fast troops never skip past targets.
@export var max_tick := 0.05
@export var speed_steps: Array[int] = [1, 2, 3]

@export_group("Rating")
@export var starting_elo := 200
@export var min_elo := 100
@export var elo_k := 32

var _prototypes := {}  # StringName -> Node3D (a Unit; typed loosely so data/ never depends on entities/)


## A unit's id is its scene's file name: entities/towers/cannon.tscn -> &"cannon".
static func id_of(scene: PackedScene) -> StringName:
	return StringName(scene.resource_path.get_file().get_basename())


func find_scene(id: StringName) -> PackedScene:
	for scene in towers + troops:
		if id_of(scene) == id:
			return scene
	return null


## A spare instance of a unit, for reading its stats (name, cost, range...)
## without spawning it. Never add it to the tree.
func prototype(id: StringName) -> Node3D:
	if not _prototypes.has(id):
		var scene := find_scene(id)
		_prototypes[id] = scene.instantiate() if scene else null
	return _prototypes[id]


func find_research(id: StringName) -> Research:
	for track in research:
		if track.id == id:
			return track
	return null


func difficulty(index: int) -> Difficulty:
	if difficulties.is_empty():
		return null
	return difficulties[clampi(index, 0, difficulties.size() - 1)]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for unit in _prototypes.values():
			if is_instance_valid(unit):
				unit.free()
