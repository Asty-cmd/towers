extends Node3D
## A placed tower: senses enemy troops in its Range, picks a target and fires
## homing projectiles. The match creates it from its record (`data`) and
## listens to `fired` and to its Health's `died`.

## Emitted for every shot; the match turns it into an attack sound.
signal fired(tower: Dictionary)

const Rules = preload("res://game/duel_rules.gd")
const ProjectileScene = preload("res://scenes/projectile/projectile.tscn")
const ModifierFactory = preload("res://scenes/projectile/modifier_factory.gd")
const FIRST_SHOT_DELAY := 0.25
## Where shots leave the tower, above its base.
const MUZZLE := Vector3(0, 1.0, 0)

var tower_id := -1
var match_model: RefCounted
## The match's record of this tower. Health is kept in step with its hp.
var data: Dictionary = {}
## Where projectiles are added; they must outlive the tower that fired them.
var projectile_parent: Node
var cooldown := FIRST_SHOT_DELAY
## ProjectileModifiers applied to every shot, rebuilt when the level changes.
var modifiers: Array = []
var enemies_in_range: Array = []

var body: MeshInstance3D

@onready var models: Node3D = $Model
@onready var pips: Node3D = $Pips
@onready var selection: Node3D = $Selection
@onready var range_area: Area3D = $Range
@onready var health: Node = $Health
@onready var health_bar: Node3D = $HealthBar

## Called by the match after add_child.
func setup(model: RefCounted, record: Dictionary, shots_parent: Node) -> void:
	match_model = model
	data = record
	tower_id = record.id
	projectile_parent = shots_parent
	position = record.position
	health.reset(record.hp, record.max_hp)
	health.health_changed.connect(_on_health_changed)
	refresh()

func _ready() -> void:
	range_area.area_entered.connect(_on_range_entered)
	range_area.area_exited.connect(_on_range_exited)

func _physics_process(delta: float) -> void:
	if not match_model.combat_active(): return
	cooldown = maxf(0.0, cooldown - delta * match_model.time_scale)
	if cooldown > 0.0: return
	var target := pick_target()
	if target == null: return
	cooldown = Rules.tower_stats(data.kind, data.level).interval
	_fire(target)

## The enemy troop in range the match's targeting rule likes best, or null.
func pick_target() -> Node3D:
	var best: Node3D = null
	var best_score := -INF
	for troop in enemies_in_range:
		var score: float = match_model.target_score(data, troop)
		if score > best_score:
			best_score = score
			best = troop
	return best

func _fire(target: Node3D) -> void:
	var projectile := ProjectileScene.instantiate()
	projectile_parent.add_child(projectile)
	projectile.launch(match_model, data, global_position + MUZZLE, target, match_model.tower_damage(data), modifiers)
	fired.emit(data)

func _on_range_entered(area: Area3D) -> void:
	var troop := area.get_parent()
	if troop.is_in_group(Rules.TEAM_GROUPS[1 - data.side]):
		enemies_in_range.append(troop)

func _on_range_exited(area: Area3D) -> void:
	enemies_in_range.erase(area.get_parent())

func _on_health_changed(value: float, maximum: float) -> void:
	data.hp = value
	data.max_hp = maximum

## Re-reads the level from the record: range, shot modifiers and model.
func refresh() -> void:
	for shape in range_area.get_children():
		shape.set_deferred("disabled", shape.name != "%s_%d" % [data.kind, data.level])
	modifiers = ModifierFactory.for_tower(Rules.tower_stats(data.kind, data.level))
	_show_model()

func set_selected(value: bool) -> void:
	selection.visible = value
	health_bar.always_show = value

## Shows this kind's model, faces it toward the enemy and tints its band.
func _show_model() -> void:
	for child in models.get_children(): child.visible = child.name == data.kind
	var shown: Node3D = models.get_node(data.kind)
	body = shown.get_node("Body")
	models.rotation.y = 0.0 if data.side == 0 else PI
	var band: MeshInstance3D = shown.get_node("Band")
	band.material_override.albedo_color = Color("748da7") if data.side == 0 else Color("a77772")
	var dimensions: Vector3 = body.mesh.size
	pips.position.z = dimensions.z * 0.5 + 0.02
	for rank in pips.get_child_count():
		pips.get_child(rank).visible = rank < data.level
	health_bar.position = Vector3(0, dimensions.y - 1.0, 0)
