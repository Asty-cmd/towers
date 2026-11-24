class_name Team
extends RefCounted
## Team ids shared by every system. Blue defends the left (-X) side, red the right (+X).

const NONE := -1
const BLUE := 0
const RED := 1
const ALL: Array[int] = [BLUE, RED]


static func other(team: int) -> int:
	return RED if team == BLUE else BLUE


static func is_valid(team: int) -> bool:
	return team == BLUE or team == RED


static func display_name(team: int) -> String:
	match team:
		BLUE: return "Blue"
		RED: return "Red"
	return "Neutral"
