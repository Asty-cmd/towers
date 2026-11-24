class_name Match
extends Node
## The match authority. Owns the phase state machine, the players and every
## unit, and makes every rule decision. Every change to the game is an action
## Dictionary passed to submit(), from the HUD and the AI alike, so the history
## can be saved, replayed or (later) sent over the network:
##   {"type": "build", "team": 0, "tower": &"cannon", "cell": Vector2i(-3, 1)}
##   {"type": "send", "team": 0, "troop": &"runner"}
##   {"type": "upgrade" | "sell" | "cycle_target", "team": 0, "unit": 12}
##   {"type": "research", "team": 0, "research": &"economy"}
##   {"type": "skip_prep", "team": 0}
## Presentation (HUD, effects) only listens to the signals. Time moves
## only through advance(), so pause, game speed and tests step the same loop.

enum Phase { PREP, BATTLE, SUDDEN_DEATH, ENDED }

## Allowed phase changes. Anything else is rejected by set_phase().
const TRANSITIONS := {
	Phase.PREP: [Phase.BATTLE, Phase.ENDED],
	Phase.BATTLE: [Phase.SUDDEN_DEATH, Phase.ENDED],
	Phase.SUDDEN_DEATH: [Phase.ENDED],
	Phase.ENDED: [],
}

signal phase_changed(phase: Phase)
signal message(text: String, team: int)
## winner is Team.BLUE, Team.RED or Team.NONE for a draw.
signal match_ended(winner: int)
signal unit_spawned(unit: Unit)
signal unit_died(unit: Unit)
signal unit_fired(unit: Unit, target: Unit, splash: bool)
signal money_changed(team: int, money: float)
signal research_changed(team: int, research: Research, level: int)
signal action_done(action: Dictionary)
signal action_rejected(action: Dictionary, reason: String)
## After every simulation step; effects and the HUD clock follow this.
signal ticked(dt: float)

@export var rules: GameRules
@export var level_scene: PackedScene
@export var difficulty_index := 0
@export var ai_enabled := true
## 0 picks a random seed. The seed drives the AI, so a seed replays a match.
@export var rng_seed := 0
## Start automatically in _ready (off when the App starts matches itself).
@export var autostart := false

@export_group("Nodes")
@export var ai: AiPlayer
@export var battlefield: Node3D
@export var units: Node3D

var phase := Phase.PREP
## Battle seconds (prep time not included).
var elapsed := 0.0
var prep_remaining := 0.0
var winner := Team.NONE
var paused := false
var speed := 1
var tick_count := 0
var board: Board
## Index is the team: [Blue, Red].
var players: Array[Player] = []
## Every accepted action: [{"tick": int, "action": Dictionary}]. Saved with the result.
var history: Array[Dictionary] = []

var _next_unit_id := 0
## Per-team round-robin cursor over the board's formation columns.
var _spawn_cursor := [0, 0]


## One side's wallet, research and stats. Health lives on the team's Base.
class Player:
	var team := 0
	var money := 0.0
	var base_income := 8.0
	## Difficulty handicap for the AI; always 1 for the human.
	var income_multiplier := 1.0
	var research_levels := {}  # StringName -> int
	var stats := {"kills": 0, "sent": 0, "built": 0, "spent": 0.0, "damage": 0.0}
	var rules: GameRules

	func _init(team_in: int, rules_in: GameRules, multiplier: float) -> void:
		team = team_in
		rules = rules_in
		money = rules.starting_money
		base_income = rules.base_income
		income_multiplier = multiplier

	## Money per second: (base + Income research) x difficulty multiplier.
	func income() -> float:
		return (base_income + research_bonus(&"income")) * income_multiplier

	func research_level(research_id: StringName) -> int:
		return research_levels.get(research_id, 0)

	## Sum of one bonus over every research track at its current level,
	## e.g. research_bonus(&"tower_health") == 0.4 after two Fortify levels.
	func research_bonus(stat: StringName) -> float:
		var total := 0.0
		for research in rules.research:
			total += research.bonus(stat, research_level(research.id))
		return total

	## Frame-by-frame income can leave an exact price a few bits short, hence the tolerance.
	func can_afford(cost: float) -> bool:
		return money + 1e-9 >= cost

	func pay(cost: float) -> bool:
		if not can_afford(cost):
			return false
		money = maxf(0.0, money - cost)
		stats.spent += cost
		return true

	func earn(amount: float) -> void:
		money = minf(rules.money_cap, money + amount)


func _ready() -> void:
	if autostart:
		start()


func _process(delta: float) -> void:
	if phase != Phase.ENDED and not paused:
		advance(delta * speed)


func start() -> void:
	# TODO: board = level_scene.instantiate(); battlefield.add_child(board); battlefield.move_child(board, 0)
	#       players = [Player.new(BLUE, rules, 1.0), Player.new(RED, rules, difficulty().ai_income_multiplier)]
	#       for team: board.base_for(team).setup(rules.base_health); hook its signals like _spawn_unit does
	#       for tower in board.preplaced_towers(): reparent to units, give it an id, tower.setup(...), board.occupy(...)
	#       prep_remaining = rules.prep_time; phase = PREP; history.clear()
	#       ai.setup(self, rng_seed if rng_seed != 0 else randi()); ai.enabled = ai_enabled
	pass


## Advances the simulation in steps of at most rules.max_tick so fast troops
## never skip past targets.
func advance(_dt: float) -> void:
	# TODO: remaining = dt; while remaining > 0.00001 and phase != ENDED:
	#           step = minf(remaining, rules.max_tick); _tick(step); remaining -= step
	#       Port: game/duel_match.gd step.
	pass


## One simulation step, in this order (port of game/duel_match.gd _tick):
##   1. battle clock, sudden-death switch at rules.sudden_death_time, income for both players
##   2. AI decision (before the prep countdown, as in the old sim)
##   3. prep countdown -> BATTLE (and return while still in PREP)
##   4. towers tick, then troops, then bases (Unit.tick)
##   5. free dead units, check for a winner, ticked.emit(dt)
func _tick(_dt: float) -> void:
	# TODO: implement the order above; tick_count += 1.
	pass


func set_phase(next: Phase) -> bool:
	if next == phase or not TRANSITIONS[phase].has(next):
		return false
	phase = next
	phase_changed.emit(phase)
	return true


func player(team: int) -> Player:
	return players[team] if team >= 0 and team < players.size() else null


func difficulty() -> Difficulty:
	return rules.difficulty(difficulty_index) if rules else null


func is_building_open() -> bool:
	return phase == Phase.PREP or phase == Phase.BATTLE


func toggle_pause() -> void:
	paused = not paused


func cycle_speed() -> void:
	var steps := rules.speed_steps
	speed = steps[(steps.find(speed) + 1) % steps.size()]


# --- Actions

## Runs one action. Returns "" on success or the reason it was refused (also
## emitted as action_rejected). The only way anything changes the match.
func submit(action: Dictionary) -> String:
	var reason := _run(action)
	if reason.is_empty():
		history.append({"tick": tick_count, "action": action})
		action_done.emit(action)
	else:
		action_rejected.emit(action, reason)
	return reason


func _run(action: Dictionary) -> String:
	var team: int = action.get("team", Team.NONE)
	if player(team) == null:
		return "Unknown team."
	match action.get("type", ""):
		"build":
			return _build(team, action.tower, action.cell)
		"send":
			return _send(team, action.troop)
		"upgrade":
			return _upgrade(team, action.unit)
		"sell":
			return _sell(team, action.unit)
		"cycle_target":
			return _cycle_target(team, action.unit)
		"research":
			return _research(team, action.research)
		"skip_prep":
			return _skip_prep()
	return "Unknown action."


## Same checks as a build without spending anything (for the placement ghost).
func check_build(_team: int, _cell: Vector2i) -> String:
	# TODO: not is_building_open() -> "Tower building is closed during sudden death."
	#       towers_of(team).size() >= rules.tower_limit -> "Tower limit reached."
	#       board.check_build(team, cell)
	return "Not implemented."


func _build(_team: int, _tower_id: StringName, _cell: Vector2i) -> String:
	# TODO: scene = rules.find_scene(tower_id); check_build; pay(rules.prototype(tower_id).cost)
	#       tower = _spawn_unit(scene, team); tower.setup(team, cell, research bonuses)
	#       tower.global_position = board.cell_to_world(cell); board.occupy(cell, tower); stats.built += 1
	#       Port: game/duel_match.gd buy_tower.
	return "Not implemented."


func _send(_team: int, _troop_id: StringName) -> String:
	# TODO: troop_count(team) >= rules.troop_limit -> "Troop capacity reached. Let your troops advance."
	#       pay; column = board.columns[_spawn_cursor[team] % size]; cursor += 1
	#       troop = _spawn_unit(scene, team); troop.setup(team, board.lane_path(team), board.spawn_offset, column, bonuses)
	#       stats.sent += 1. Port: game/duel_match.gd send_troop and _spawn.
	return "Not implemented."


func _upgrade(_team: int, _unit_id: int) -> String:
	# TODO: own tower below max level; pay(tower.upgrade_cost()); level += 1; invested += cost; apply_stats
	#       Port: game/duel_match.gd upgrade_tower.
	return "Not implemented."


func _sell(_team: int, _unit_id: int) -> String:
	# TODO: own tower; earn(tower.sell_value(rules.sell_refund)); board.release(cell); queue_free
	return "Not implemented."


func _cycle_target(_team: int, _unit_id: int) -> String:
	# TODO: own tower; tower.targeting.cycle_priority()
	return "Not implemented."


func _research(_team: int, _research_id: StringName) -> String:
	# TODO: research = rules.find_research(id); below max level; pay(research.cost_at(level)); level += 1
	#       re-apply stats on this team's towers (Fortify); research_changed.emit
	#       Port: game/duel_match.gd buy_research.
	return "Not implemented."


func _skip_prep() -> String:
	# TODO: only during PREP; prep_remaining = 0; set_phase(BATTLE); message "Battle started!..."
	return "Not implemented."


# --- Queries

func towers_of(_team: int) -> Array[Tower]:
	# TODO: living towers of `team` under `units`.
	return []


func troop_count(_team: int) -> int:
	# TODO: living troops of `team` under `units`.
	return 0


func find_unit(_unit_id: int) -> Unit:
	# TODO: search `units` children by unit_id.
	return null


# --- Internals

func _spawn_unit(_scene: PackedScene, _team: int) -> Unit:
	# TODO: unit = scene.instantiate(); unit.unit_id = next id; unit.team = team
	#       connect died -> _on_unit_died, damaged -> _on_unit_damaged, fired -> unit_fired.emit
	#       units.add_child(unit); unit_spawned.emit(unit)
	return null


## Rewards: troop kills pay the bounty and count a kill; destroyed towers pay
## rules.tower_kill_reward of their cost and free their cell.
func _on_unit_died(_unit: Unit, _killer_team: int) -> void:
	# TODO: see doc above; unit_died.emit(unit). Port: _damage_troop / _damage_tower.
	pass


## Damage to enemy towers pays rules.tower_damage_reward per point to the attacker.
func _on_unit_damaged(_unit: Unit, _amount: float, _source_team: int) -> void:
	# TODO: see doc above; also add to the attacker's stats.damage.
	pass


func _check_winner() -> void:
	# TODO: both bases dead -> draw (Team.NONE); one dead -> the other team wins.
	#       set_phase(ENDED); winner = ...; match_ended.emit(winner)
	pass
