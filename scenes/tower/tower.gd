
extends Node3D
## A placed tower: senses enemy troops in its Range, picks a target and fires
## homing projectiles. The match owns its stats and HP.

## Emitted for every shot; main plays the attack sound.
signal fired(tower: Dictionary)

const Rules = preload("res://game/duel_rules.gd")
const ProjectileScene = preload("res://scenes/projectile/projectile.tscn")
const ModifierFactory = preload("res://scenes/projectile/modifier_factory.gd")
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
var enemies_in_range: Array = []

var _kind := ""
var _side := -1
var _level := 0
var _selected := false
var _last_data: Dictionary = {}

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
	if not match_model.combat_active(): return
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
	for troop in enemies_in_range:
		var score: float = match_model.target_score(_last_data, troop)
		if score > best_score:
			best_score = score
			best = troop
	return best

func _fire(target: Node3D) -> void:
	var projectile := ProjectileScene.instantiate()
	projectile_parent.add_child(projectile)
	projectile.launch(match_model, _last_data, global_position + MUZZLE, target, match_model.tower_damage(_last_data), modifiers)
	fired.emit(_last_data)

func _on_range_entered(area: Area3D) -> void:
	var troop := area.get_parent()
	if troop.is_in_group(Rules.TEAM_GROUPS[1 - _side]):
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
		var stats: Dictionary = Rules.tower_stats(kind, level)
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

## Shows this kind's model, faces it toward the enemy and tints its band.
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
