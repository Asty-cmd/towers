extends RefCounted
## Scene-tree groups that say who a unit fights for. Troops join TROOPS and
## their side's group; towers join TOWERS and theirs. Anything in TROOPS but
## not in your own side's group is an enemy, so no unit needs a reference to
## the other side to know whom to shoot. This file is the one place that
## knows the group names.

const TROOPS := &"troops"
const TOWERS := &"towers"


static func group(side: int) -> StringName:
	return StringName("team_%d" % side)


## Puts `node` in the `kind` group and in `side`'s team group (and in no other
## team group).
static func join(node: Node, kind: StringName, side: int) -> void:
	for other in [group(0), group(1)]:
		if node.is_in_group(other):
			node.remove_from_group(other)
	node.add_to_group(kind)
	node.add_to_group(group(side))


## True when `node` is a live `kind` unit that does not fight for `side`.
## Untyped on purpose: callers may hold a reference to a freed node.
static func is_enemy(node: Variant, kind: StringName, side: int) -> bool:
	if not is_instance_valid(node) or not node is Node:
		return false
	return node.is_in_group(kind) and node.is_in_group(group(1 - side))
