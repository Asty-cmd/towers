extends RefCounted
## Shared, symmetric prices and combat rules for the player and AI.
const TOWER_LIMIT := 18
const SUDDEN_DEATH_TIME := 600.0 # Battle seconds
const TOWERS: Dictionary = {
	"sentry": {"name": "Tower", "description": "The original $50 tower. Reliable single-target defense.", "cost": 50, "hp": 150.0, "damage": 12.0, "interval": 0.8, "range": 7.0, "splash": 0.0, "slow": 0.0, "color": Color("292929")},
	"cannon": {"name": "Cannon", "description": "Heavy shells damage groups of troops.", "cost": 100, "hp": 190.0, "damage": 28.0, "interval": 1.8, "range": 7.5, "splash": 2.0, "slow": 0.0, "color": Color("3a3430")},
	"frost": {"name": "Frost Tower", "description": "Slows its target so your other towers have more time to fire.", "cost": 80, "hp": 135.0, "damage": 6.0, "interval": 0.95, "range": 7.0, "splash": 0.0, "slow": 0.45, "color": Color("344047")},
	"sniper": {"name": "Longbow", "description": "Long-range shots punish high-health troops.", "cost": 130, "hp": 110.0, "damage": 45.0, "interval": 2.0, "range": 11.0, "splash": 0.0, "slow": 0.0, "color": Color("38333d")}
}
## Scene-tree group of each side's troops on the lane, indexed by side.
const TEAM_GROUPS: Array[StringName] = [&"blue", &"red"]
const TROOPS: Dictionary = {
	"soldier": {"name": "Troop", "description": "The original $10 troop. A dependable front-line fighter.", "cost": 10, "hp": 35.0, "damage": 7.0, "interval": 0.9, "speed": 2.7, "range": 1.25, "structure_range": 2.6, "tower_mult": 1.0, "bounty": 3, "color": Color("4b4b4b")},
	"runner": {"name": "Runner", "description": "Fast and cheap pressure. Fragile without a front line.", "cost": 18, "hp": 32.0, "damage": 6.0, "interval": 0.65, "speed": 4.4, "range": 1.15, "structure_range": 2.6, "tower_mult": 0.8, "bounty": 4, "color": Color("746953")},
	"hulk": {"name": "Guardian", "description": "A slow, durable shield for your attacking force.", "cost": 45, "hp": 230.0, "damage": 17.0, "interval": 1.25, "speed": 1.65, "range": 1.5, "structure_range": 2.8, "tower_mult": 1.0, "bounty": 10, "color": Color("4a4f46")},
	"sapper": {"name": "Sapper", "description": "Prioritizes enemy towers. Demolition shells deal triple structure damage.", "cost": 35, "hp": 55.0, "damage": 14.0, "interval": 1.5, "speed": 2.1, "range": 1.4, "structure_range": 6.6, "tower_mult": 3.0, "bounty": 8, "color": Color("665044")},
	"ranger": {"name": "Ranger", "description": "Ranged support. Keep a Guardian ahead of it.", "cost": 30, "hp": 48.0, "damage": 11.0, "interval": 1.1, "speed": 2.15, "range": 5.5, "structure_range": 6.4, "tower_mult": 1.0, "bounty": 7, "color": Color("4c5260")}
}
const RESEARCH: Dictionary = {
	"economy": {"name": "Income", "description": "+3 income per second each level.", "cost": 100},
	"army": {"name": "Army", "description": "+15% troop health and damage each level.", "cost": 90},
	"fortify": {"name": "Fortify", "description": "+20% tower health and +10% tower damage each level.", "cost": 90}
}
const DIFFICULTIES: Array = ["Recruit", "Regular", "Veteran", "Elite", "Master"]
const DIFFICULTY_ELO: Array[int] = [200, 400, 600, 800, 1000]
const AI_INCOME_MULTIPLIERS: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0]
const STARTING_ELO := 200
const MIN_ELO := 100
const ELO_K := 32
const TARGETS: Array = ["First", "Strongest", "Nearest"]
## Highest tower and research level.
const MAX_LEVEL := 3
const SELL_REFUND := 0.7
const ARMY_BONUS := 0.15

static func difficulty_label(mode: int) -> String:
	var rank := clampi(mode, 0, DIFFICULTIES.size() - 1)
	return "%s · %d ELO" % [DIFFICULTIES[rank], DIFFICULTY_ELO[rank]]

## Shared by the menu preview and final result, so the displayed stakes agree.
static func elo_after_result(player_elo: int, mode: int, score: float) -> int:
	var current := maxi(MIN_ELO, player_elo)
	var rank := clampi(mode, 0, DIFFICULTY_ELO.size() - 1)
	var expected := 1.0 / (1.0 + pow(10.0, float(DIFFICULTY_ELO[rank] - current) / 400.0))
	var result := clampf(score, 0.0, 1.0)
	var change := roundi(ELO_K * (result - expected))
	# Integer rounding must not create an effective upper rating limit.
	if result == 1.0: change = maxi(1, change)
	elif result == 0.0: change = mini(-1, change)
	return maxi(MIN_ELO, current + change)

static func tower_stats(kind: String, level: int = 1) -> Dictionary:
	if not TOWERS.has(kind): return {}
	var value: Dictionary = TOWERS[kind].duplicate(true)
	var rank := clampi(level, 1, 3)
	value.hp *= pow(1.45, rank - 1)
	value.damage *= pow(1.5, rank - 1)
	value.range += (rank - 1) * 0.7
	value.interval *= pow(0.94, rank - 1)
	value["level"] = rank
	return value

static func troop_stats(kind: String) -> Dictionary:
	return TROOPS.get(kind, {}).duplicate(true)

## Troop health and damage multiplier at an Army research level.
static func army_multiplier(level: int) -> float:
	return 1.0 + level * ARMY_BONUS

static func sell_value(invested: int) -> int:
	return floori(invested * SELL_REFUND)

static func upgrade_cost(kind: String, level: int) -> int:
	if not TOWERS.has(kind) or level >= MAX_LEVEL: return 0
	return int(round(TOWERS[kind].cost * (0.8 if level <= 1 else 1.3)))

static func research_cost(kind: String, level: int) -> int:
	if not RESEARCH.has(kind) or level >= MAX_LEVEL: return 0
	return int(RESEARCH[kind].cost) + level * 70
