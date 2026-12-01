extends RefCounted
## The lane as a queue of cells: the only troop bookkeeping the match keeps.
## Index 0 is the player's (side 0) base cell and the last index is the AI's;
## side 0 walks toward higher indices, side 1 toward lower ones. Each cell
## holds at most one troop (of either side), so "what is in front of me" is
## just the next few cells in the walking direction.
##
## Troops decide everything else themselves (scenes/troop/troop.gd): they ask
## the lane whether the next cell is free, move into it, and look ahead along
## it for enemies to attack.

## Lane cells in side 0's walking order (from the Board).
var cells: Array[Vector2i] = []
## World position of each cell's centre at troop height.
var points: Array[Vector3] = []
## Length of one cell step in world units.
var cell_length := 2.0
## Cells out from its own base where a side's troops enter the lane.
var spawn_steps := 1

var _occupants: Array = []


func _init(board: Node, troop_height: float = 0.5) -> void:
	cells = board.lane(0)
	spawn_steps = board.spawn_steps
	cell_length = board.cell_size.x
	for cell in cells:
		points.append(board.cell_to_world(cell) + Vector3.UP * troop_height)
	_occupants.resize(cells.size())


func size() -> int:
	return cells.size()


## +1 for side 0, -1 for side 1.
func direction(side: int) -> int:
	return 1 if side == 0 else -1


## Index of `side`'s own base cell.
func base_index(side: int) -> int:
	return 0 if side == 0 else cells.size() - 1


## Where `side`'s new troops enter the lane.
func spawn_index(side: int) -> int:
	return base_index(side) + direction(side) * mini(spawn_steps, cells.size() - 1)


## Cells a troop of `side` at `index` has walked from its own base.
func steps_from_base(side: int, index: int) -> int:
	return (index - base_index(side)) * direction(side)


## Cells between `index` and the enemy base of `side`.
func steps_to_enemy_base(side: int, index: int) -> int:
	return (base_index(1 - side) - index) * direction(side)


func has_index(index: int) -> bool:
	return index >= 0 and index < cells.size()


func is_base(index: int) -> bool:
	return index == 0 or index == cells.size() - 1


## The troop standing in cell `index`, or null.
func occupant(index: int) -> Object:
	if not has_index(index): return null
	var troop: Object = _occupants[index]
	return troop if is_instance_valid(troop) else null


## True when a troop may step into `index`: a free lane cell between the bases.
func is_free(index: int) -> bool:
	return has_index(index) and not is_base(index) and occupant(index) == null


## Puts `troop` into the free cell `index`.
func place(troop: Object, index: int) -> bool:
	if not is_free(index): return false
	_occupants[index] = troop
	return true


## Moves `troop` from `from` into the free cell `to`.
func move(troop: Object, from: int, to: int) -> bool:
	if occupant(from) != troop or not is_free(to): return false
	_occupants[from] = null
	_occupants[to] = troop
	return true


## Frees whichever cell `troop` holds.
func remove(troop: Object) -> void:
	for index in _occupants.size():
		if _occupants[index] == troop: _occupants[index] = null


## The first enemy of `side` within `reach` cells ahead of `index` (allies in
## between do not block it, so ranged troops fire past their front line).
func enemy_ahead(side: int, index: int, reach: int) -> Object:
	for step in range(1, reach + 1):
		var troop := occupant(index + direction(side) * step)
		if troop != null and troop.side != side: return troop
	return null
