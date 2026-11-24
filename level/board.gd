@tool
class_name Board
extends GridMap
## A level. The root of every level scene (levels/*.tscn) is this GridMap:
## paint tiles to lay out the battlefield, and drop the two bases (and any
## pre-placed towers) in as children. Unit children snap to the nearest cell
## while you move them in the editor, so they behave like GridMap pieces but
## stay real scenes with health, turrets and so on.
##
## Tiles mean something by their MeshLibrary item name (level/tiles.tres):
##   lane      troops walk along connected lane tiles from base to base
##   pad_blue  Blue may build here
##   pad_red   Red may build here
##   other     decoration (ground, blocked)
## Cells are Vector2i(x, z) on GridMap layer y = 0.

@export var display_name := "Duel"
@export var lane_tile: StringName = &"lane"
## Index is the team: [Blue, Red].
@export var pad_tiles: Array[StringName] = [&"pad_blue", &"pad_red"]
## Troops appear this far along the lane from their own base.
@export var spawn_offset := 2.0
## Sideways formation offsets that new troops cycle through.
@export var columns: Array[float] = [0.0, -0.9, 0.9]
@export var snap_in_editor := true

var _occupied := {}  # Vector2i -> Tower


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and snap_in_editor:
		snap_children()


## Moves every Unit child onto the centre of the cell it is over.
func snap_children() -> void:
	for child in get_children():
		if not child is Unit:
			continue
		var cell := local_to_map(child.position)
		var centre := map_to_local(Vector3i(cell.x, 0, cell.z))
		if not child.position.is_equal_approx(centre):
			child.position = centre


# --- Tiles

func tile_at(cell: Vector2i) -> StringName:
	var item := get_cell_item(Vector3i(cell.x, 0, cell.y))
	if item == INVALID_CELL_ITEM or mesh_library == null:
		return &""
	return StringName(mesh_library.get_item_name(item))


func is_lane(cell: Vector2i) -> bool:
	return tile_at(cell) == lane_tile


## The team that may build on this cell, or Team.NONE.
func pad_owner(cell: Vector2i) -> int:
	return pad_tiles.find(tile_at(cell))


func world_to_cell(world: Vector3) -> Vector2i:
	var cell := local_to_map(to_local(world))
	return Vector2i(cell.x, cell.z)


## World position of the cell's centre on the ground.
func cell_to_world(cell: Vector2i) -> Vector3:
	return to_global(map_to_local(Vector3i(cell.x, 0, cell.y)))


# --- Objects placed in the level

func base_for(team: int) -> Base:
	for child in get_children():
		if child is Base and child.team == team:
			return child
	return null


## Towers placed in the editor. Match takes them over at the start.
func preplaced_towers() -> Array[Tower]:
	var found: Array[Tower] = []
	for child in get_children():
		if child is Tower:
			found.append(child)
	return found


# --- Building

func occupy(cell: Vector2i, tower: Tower) -> void:
	_occupied[cell] = tower


func release(cell: Vector2i) -> void:
	_occupied.erase(cell)


func tower_at(cell: Vector2i) -> Tower:
	return _occupied.get(cell)


## "" when `team` may build at `cell`, otherwise the reason it can't.
## The tower limit and phase are Match's job, not the board's.
func check_build(_team: int, _cell: Vector2i) -> String:
	# TODO: owner = pad_owner(cell)
	#       is_lane(cell) or owner == Team.NONE -> "Keep the route clear."
	#       owner != team -> "Build in your own territory."
	#       _occupied.has(cell) -> "That tile is taken."
	#       Port: game/duel_match.gd can_build.
	return "Not implemented."


## Every cell `team` could build on right now, sorted by x then z (the AI picks from these).
func buildable_cells(_team: int) -> Array[Vector2i]:
	# TODO: cells of get_used_cells_by_item(pad item for team) where check_build(team, cell) == ""; sort.
	return []


# --- Lanes

## The lane as world points (cell centres) in walking order for `team`: from
## the lane cell under its own base to the one under the enemy base, following
## neighbouring lane tiles. MoverComponent walks this.
func lane_path(_team: int) -> PackedVector3Array:
	# TODO: start = world_to_cell(base_for(team).global_position); goal = same for the enemy base
	#       breadth-first search over the 4 neighbours where is_lane(cell), from start to goal
	#       walk the parents back from goal, convert each cell with cell_to_world
	#       (several lanes later: one path per lane tile touching the base cell)
	return PackedVector3Array()
