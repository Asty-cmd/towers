extends RefCounted
## What the HUD shows. duel_main fills it and emits `changed`; the HUD panels
## listen and redraw.
signal changed

var money := 0.0
var income := 0.0
var health := 0.0
var max_health := 0.0
var enemy_health := 0.0
var enemy_max_health := 0.0
var phase := "prep"
var sudden_death := false
var paused := false
var prep_remaining := 0.0
var elapsed := 0.0
var difficulty := 0
var speed := 1
var units := 0
var ai_units := 0
var towers := 0
var ai_towers := 0
var tower_kind := "sentry"
var troop_kind := "soldier"
## Tower kind being placed, or "" when not placing.
var building := ""
## Info of the player's selected tower, or {}.
var selected: Dictionary = {}
## Info of a clicked enemy tower or troop, or {}.
var inspected: Dictionary = {}
var research: Dictionary = {"economy": 0, "army": 0, "fortify": 0}
var elo := 0
var sound := true

## "Friendly" or "Enemy" for an entity info dictionary.
static func side_name(info: Dictionary) -> String:
	return "Enemy" if info.side == 1 else "Friendly"

## e.g. "Enemy Ranger".
static func title(info: Dictionary) -> String:
	return "%s %s" % [side_name(info), info.name]
