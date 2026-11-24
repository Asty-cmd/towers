class_name PlayerController
extends Node3D
## The human player's hands: turns mouse and keyboard input (Input Map actions)
## into action Dictionaries for Match.submit. The HUD calls the request_*
## methods and listens to the signals; it never touches towers directly.
##
## Placement state machine:
##   IDLE --begin_placing()--> PLACING --click valid cell--> PLACING (stays, like before)
##   PLACING --cancel / Esc / right-click / can't afford--> IDLE

enum Mode { IDLE, PLACING }

signal mode_changed(mode: Mode)
signal selection_changed(tower: Tower)
signal hover_changed(cell: Vector2i, valid: bool)
signal tower_choice_changed(id: StringName)
signal troop_choice_changed(id: StringName)

@export var match_node: Match
@export_enum("Blue", "Red") var team := 0
@export var ghost_material: Material
@export var invalid_ghost_material: Material
@export var ghost_root: Node3D
@export var range_ring: MeshInstance3D
## Physics layers hit by the mouse ray: terrain (1) and pickable (5).
@export_flags_3d_physics var pick_mask := 17

var mode := Mode.IDLE
var tower_choice: StringName = &"sentry"
var troop_choice: StringName = &"soldier"
var selected: Tower
var hovered_cell := Vector2i.ZERO
var hovered_tower: Tower

var _ghosts := {}  # StringName -> Node3D (built once, reused)


func choose_tower(id: StringName) -> void:
	tower_choice = id
	tower_choice_changed.emit(id)
	begin_placing()


func choose_troop(id: StringName) -> void:
	troop_choice = id
	troop_choice_changed.emit(id)


func begin_placing() -> void:
	# TODO: mode = PLACING; show _ghost_for(tower_choice) and the range ring; mode_changed.emit(mode)
	pass


func cancel() -> void:
	# TODO: hide ghost and ring; mode = IDLE; select(null); mode_changed.emit(mode)
	pass


func select(_tower: Tower) -> void:
	# TODO: toggle old/new tower SelectionFrame + HealthBar3D.always_visible; selection_changed.emit
	pass


# --- Used by the HUD and the input below.

func request_build(cell: Vector2i) -> void:
	match_node.submit({"type": "build", "team": team, "tower": tower_choice, "cell": cell})


func request_send() -> void:
	match_node.submit({"type": "send", "team": team, "troop": troop_choice})


func request_upgrade() -> void:
	if selected:
		match_node.submit({"type": "upgrade", "team": team, "unit": selected.unit_id})


func request_sell() -> void:
	if selected:
		match_node.submit({"type": "sell", "team": team, "unit": selected.unit_id})
		select(null)


func request_cycle_target() -> void:
	if selected:
		match_node.submit({"type": "cycle_target", "team": team, "unit": selected.unit_id})


func request_research(id: StringName) -> void:
	match_node.submit({"type": "research", "team": team, "research": id})


## Space: skip prep during PREP, otherwise toggle pause (same as before).
func request_skip_or_pause() -> void:
	if match_node.phase == Match.Phase.PREP:
		match_node.submit({"type": "skip_prep", "team": team})
	else:
		match_node.toggle_pause()


func _unhandled_input(_event: InputEvent) -> void:
	# TODO: map Input Map actions (project.godot):
	#   build_tower -> begin_placing; send_troop -> request_send; cancel -> cancel (or pause when idle)
	#   primary_click -> request_build(hovered_cell) while PLACING, else select(hovered_tower)
	#   skip_or_pause, pause, cycle_speed, upgrade_tower, sell_tower
	#   select_tower_1..4 / select_troop_1..5 -> rules.towers / rules.troops order
	pass


func _physics_process(_delta: float) -> void:
	# TODO: skip while get_viewport().gui_get_hovered_control() != null
	#       ray from the camera through the mouse (pick_mask, collide_with_areas)
	#       hit a tower's PickArea -> hovered_tower; hit terrain -> hovered_cell = match_node.board.world_to_cell
	#       while PLACING: move ghost/ring, tint by match_node.check_build(team, cell) == ""; hover_changed.emit
	pass


## A translucent copy of the tower's "Model" node, built once per kind.
func _ghost_for(_id: StringName) -> Node3D:
	# TODO: duplicate match_node.rules.prototype(id).get_node("Model"), apply ghost_material to every
	#       MeshInstance3D, add under ghost_root, cache in _ghosts.
	return null
