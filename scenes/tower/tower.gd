
extends Node3D
## A placed tower. The match (model) owns its stats, HP and the damage rules;
## this node runs the tower itself: its Range sphere (Area3D) notices enemy
## troops entering and leaving, it picks a target with the match's targeting
## rule, and on its own clock it fires homing projectiles carrying its
## projectile modifiers. Main only creates and removes tower nodes. Its Health
## (HealthComponent) mirrors the record's HP, and the HealthBar child listens
## to it.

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

## This kind's body mesh in Model (set when the kind is shown).
var body: MeshInstance3D

@onready var models: Node3D = $Model
@onready var pips: Node3D = $Pips
@onready var selection: Node3D = $Selection
@onready var range_area: Area3D = $Range
@onready var health: Node = $Health
@onready var health_bar: Node3D = $HealthBar

## Connects this node to its match record. Called by main after add_child.
func setup(model: RefCounted, data: Dictionary, shots_parent: Node) -> void:
	match_model = model
	tower_id = data.id
	projectile_parent = shots_parent
	sync(data)

func _ready() -> void:
	range_area.area_entered.connect(_on_range_entered)
	range_area.area_exited.connect(_on_range_exited)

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
		if troop.health.is_dead() or not troop.is_on_lane(): continue
		var score: float = match_model.target_score(_last_data, troop)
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
		# Each kind and level has its own range sphere in tower.tscn (radius =
		# that kind's range in duel_rules.gd + 0.7 per level); only this one is on.
		for shape in range_area.get_children():
			shape.set_deferred("disabled", shape.name != "%s_%d" % [kind, level])
		modifiers = ModifierFactory.for_tower(stats)
		_show_model()
		health.reset(data.get("hp", 1.0), maxf(1.0, data.get("max_hp", 1.0)))
	var hp: float = data.get("hp", 1.0)
	health.set_health(hp, maxf(1.0, data.get("max_hp", hp)))
	health_bar.always_show = _selected

func set_selected(value: bool) -> void:
	_selected = value
	if is_instance_valid(selection):
		selection.visible = value
	if not _last_data.is_empty():
		sync(_last_data)

## Shows this kind's model from tower.tscn, faces it toward the enemy, tints
## its band with the team colour and shows one pip per level.
func _show_model() -> void:
	for child in models.get_children(): child.visible = child.name == _kind
	var shown: Node3D = models.get_node(_kind)
	body = shown.get_node("Body")
	models.rotation.y = 0.0 if _side == 0 else PI
	var band: MeshInstance3D = shown.get_node("Band")
	band.material_override.albedo_color = Color("748da7") if _side == 0 else Color("a77772")
	var dimensions: Vector3 = body.mesh.size
	pips.position.z = dimensions.z * 0.5 + 0.02
	for rank in pips.get_child_count():
		pips.get_child(rank).visible = rank < _level
	health_bar.position = Vector3(0, dimensions.y - 1.0, 0)
