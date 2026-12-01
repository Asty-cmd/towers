class_name Board
extends GridMap
## The battlefield. Paint it in the editor with the GridMap panel; the rules
## read the tiles by their MeshLibrary item name (level/tiles.tres):
##   lane       troops walk along connected lane tiles from base to base
##   pad_blue   the player (side 0) may build here
##   pad_red    the AI (side 1) may build here
##   ground / blocked   decoration only
##
## Cells are Vector2i(x, z) on GridMap layer y = 0. Every cell <-> world
## conversion goes through map_to_local / local_to_map plus the node's own
## transform, so the level can be moved, re-tiled or swapped without touching
## any gameplay code. The match builds its lane queue (game/lane.gd) from
## lane() and never does grid arithmetic itself.

@export var display_name := "Frontline"
@export var lane_tile: StringName = &"lane"
## Index is the side: [player, AI].
@export var pad_tiles: Array[StringName] = [&"pad_blue", &"pad_red"]
## The lane cell under each side's base. Troops walk from their own base cell
## to the enemy's along lane tiles.
@export var base_cells: Array[Vector2i] = [Vector2i(-9, 0), Vector2i(9, 0)]
## How many lane cells out from their own base new troops appear.
@export var spawn_steps := 1

var _lanes := {}       # side -> Array[Vector2i], walking order (own base first)


# --- Cell <-> world

## World position of the centre of `cell`, on the ground.
func cell_to_world(cell: Vector2i) -> Vector3:
	return _local_to_world(map_to_local(Vector3i(cell.x, 0, cell.y)))


## The cell under a world position (height is ignored).
func world_to_cell(world: Vector3) -> Vector2i:
	var cell := local_to_map(_world_to_local(world))
	return Vector2i(cell.x, cell.z)


func _local_to_world(local: Vector3) -> Vector3:
	return to_global(local) if is_inside_tree() else transform * local


func _world_to_local(world: Vector3) -> Vector3:
	return to_local(world) if is_inside_tree() else transform.affine_inverse() * world


# --- Tiles

## The MeshLibrary item name painted at `cell`, or &"" when empty.
func tile_at(cell: Vector2i) -> StringName:
	var item := get_cell_item(Vector3i(cell.x, 0, cell.y))
	if item == INVALID_CELL_ITEM or mesh_library == null:
		return &""
	return StringName(mesh_library.get_item_name(item))


func has_cell(cell: Vector2i) -> bool:
	return get_cell_item(Vector3i(cell.x, 0, cell.y)) != INVALID_CELL_ITEM


func is_lane(cell: Vector2i) -> bool:
	return tile_at(cell) == lane_tile


## The side that may build on `cell`, or -1 when nobody may.
func pad_owner(cell: Vector2i) -> int:
	return pad_tiles.find(tile_at(cell))


## Every pad cell painted for `side`, sorted by x and then z.
func pad_cells(side: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if mesh_library == null or side < 0 or side >= pad_tiles.size():
		return cells
	var item := mesh_library.find_item_by_name(pad_tiles[side])
	if item < 0:
		return cells
	for cell in get_used_cells_by_item(item):
		if cell.y == 0:
			cells.append(Vector2i(cell.x, cell.z))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	return cells


# --- Bases and lanes

func base_position(side: int) -> Vector3:
	return cell_to_world(base_cells[side])


## The lane `side`'s troops walk: cells from its own base to the enemy base.
func lane(side: int) -> Array[Vector2i]:
	if not _lanes.has(side):
		var path := _find_lane(base_cells[side], base_cells[1 - side])
		_lanes[side] = path
	return _lanes[side]


## Forget cached lanes after repainting tiles at runtime.
func refresh() -> void:
	_lanes.clear()


## Breadth-first search over lane tiles. Falls back to a straight hop (with a
## warning) when the painted lane does not connect the two bases.
func _find_lane(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var came_from := {start: start}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			break
		for step in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next: Vector2i = cell + step
			if not came_from.has(next) and (is_lane(next) or next == goal):
				came_from[next] = cell
				queue.append(next)
	var path: Array[Vector2i] = []
	if not came_from.has(goal):
		push_warning("%s: no lane connects %s to %s" % [name, start, goal])
		path.assign([start, goal])
		return path
	var cell := goal
	while cell != start:
		path.push_front(cell)
		cell = came_from[cell]
	path.push_front(start)
	return path
