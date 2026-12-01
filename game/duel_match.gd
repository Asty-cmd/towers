extends RefCounted
## Match rules: economy, phases, towers, AI and bases. Troops and towers run
## themselves; the match spawns them, listens to their signals (death, attacks)
## and calls each troop's tick() every step.
const Rules = preload("res://game/duel_rules.gd")
const Brain = preload("res://game/duel_ai.gd")
const Lane = preload("res://game/lane.gd")
const TowerScene = preload("res://scenes/tower/tower.tscn")
## Kind -> troop scene. duel_main injects its exported table.
var troop_scenes: Dictionary = {
	"soldier": preload("res://scenes/troop/troop.tscn"),
	"runner": preload("res://scenes/troop/runner.tscn"),
	"hulk": preload("res://scenes/troop/guardian.tscn"),
	"sapper": preload("res://scenes/troop/sapper.tscn"),
	"ranger": preload("res://scenes/troop/ranger.tscn"),
}
## Heights above the board surface for model positions.
const TROOP_HEIGHT := 0.5
const TOWER_HEIGHT := 1.5
const BASE_REACH := 3
var board: Node
var players: Array = []
var towers: Array = []
## Live troop nodes, in spawn order (troops waiting at their base included).
var troops: Array = []
var lane: RefCounted
## Where troop and tower nodes are added (main sets its world; defaults to the board).
var world: Node
## Where towers add their projectiles (defaults to the board).
var projectile_parent: Node
var research: Array = [{"economy": 0, "army": 0, "fortify": 0}, {"economy": 0, "army": 0, "fortify": 0}]
var events: Array = []
var phase := "prep"
var winner := -1
var prep_remaining := 25.0
var elapsed := 0.0
var ai_status := "Waiting"
## How fast tower and projectile nodes run their own clocks: the game speed,
## or 0 while paused, in a menu or after the match. Set by main every frame.
var time_scale := 1.0
var ai_enabled := true
var last_error := ""
var difficulty := 0
var ai: RefCounted
var _id := 0
var _base_timers: Array[float] = [0.0, 0.0]

func _init(level: Node, mode: int = 0, seed_value: int = randi()) -> void:
	assert(level != null and level.has_method("pad_owner"), "A match needs a Board to play on.")
	board = level
	world = level
	projectile_parent = level
	lane = Lane.new(level, TROOP_HEIGHT)
	difficulty = clampi(mode, 0, Rules.DIFFICULTIES.size() - 1)
	for side in range(2):
		players.append({"money": 500.0, "health": 500.0, "max_health": 500.0, "income": 8.0, "kills": 0, "sent": 0, "damage": 0.0, "spent": 0.0, "built": 0})
	players[1].income *= Rules.AI_INCOME_MULTIPLIERS[difficulty]
	ai = Brain.new(difficulty, seed_value)

func is_sudden_death() -> bool:
	return phase == "battle" and elapsed >= Rules.SUDDEN_DEATH_TIME

func can_build(side: int, cell: Vector2i) -> bool:
	if side not in [0, 1] or phase == "ended" or is_sudden_death(): return false
	if board.pad_owner(cell) != side: return false
	var total := 0
	for tower in towers:
		if tower.cell == cell: return false
		if tower.side == side: total += 1
	return total < Rules.TOWER_LIMIT

func buy_tower(side: int, kind: String, cell: Vector2i) -> bool:
	if is_sudden_death(): return _fail("Tower building is closed during sudden death.")
	if not Rules.TOWERS.has(kind) or not can_build(side, cell): return _fail("Build on an empty tile in your own territory. Keep the route clear.")
	var stats: Dictionary = Rules.tower_stats(kind)
	if not _pay(side, stats.cost): return false
	_id += 1
	var hp: float = stats.hp * (1.0 + research[side].fortify * 0.2)
	var position: Vector3 = board.cell_to_world(cell) + Vector3.UP * TOWER_HEIGHT
	var tower := {"id": _id, "side": side, "kind": kind, "cell": cell, "position": position, "hp": hp, "max_hp": hp, "level": 1, "target": "First", "kills": 0, "damage_done": 0.0, "invested": int(stats.cost)}
	tower.node = TowerScene.instantiate()
	world.add_child(tower.node)
	tower.node.setup(self, tower, projectile_parent)
	tower.node.health.died.connect(_on_tower_died.bind(tower))
	tower.node.fired.connect(_on_tower_fired)
	towers.append(tower)
	players[side].built += 1
	_event({"type": "build", "to": position, "side": side})
	return true

func send_troop(side: int, kind: String, count: int = 1) -> bool:
	if side not in [0, 1] or phase == "ended" or not Rules.TROOPS.has(kind) or count != 1: return _fail("Order one troop at a time.")
	if troop_counts(side) >= 60: return _fail("Troop capacity reached. Let your troops advance.")
	if not _pay(side, int(Rules.TROOPS[kind].cost)): return false
	_spawn(side, kind)
	players[side].sent += 1
	return true

func get_tower(id: int) -> Dictionary:
	for tower in towers:
		if tower.id == id: return tower
	return {}

## Troop and tower nodes belong to the match: when it is thrown away, so are
## they. (A dying object can't call its own methods, so this repeats the loops.)
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for troop in troops:
		if is_instance_valid(troop): troop.queue_free()
	for tower in towers:
		if is_instance_valid(tower.node): tower.node.queue_free()

func clear_actors() -> void:
	for troop in troops:
		if is_instance_valid(troop): troop.queue_free()
	for tower in towers:
		if is_instance_valid(tower.node): tower.node.queue_free()
	troops.clear()
	towers.clear()

func get_troop(id: int) -> Node3D:
	for troop in troops:
		if troop.id == id: return troop
	return null

func combat_active() -> bool:
	return phase == "battle" and time_scale > 0.0

func report_explosion(from: Vector3, at: Vector3, side: int) -> void:
	_event({"type": "explosion", "from": from, "to": at, "side": side})

func troop_counts(side: int) -> int:
	var count := 0
	for troop in troops:
		if troop.side == side: count += 1
	return count

func upgrade_tower(side: int, id: int) -> bool:
	var tower := get_tower(id)
	if phase == "ended" or tower.is_empty() or tower.side != side or tower.level >= Rules.MAX_LEVEL: return _fail("Select one of your towers below level 3.")
	var cost: int = Rules.upgrade_cost(tower.kind, tower.level)
	if not _pay(side, cost): return false
	tower.level += 1
	tower.invested += cost
	tower.node.refresh()
	_refit(tower)
	_event({"type": "upgrade", "to": tower.position, "side": side})
	return true

func sell_tower(side: int, id: int) -> bool:
	var tower := get_tower(id)
	if phase == "ended" or tower.is_empty() or tower.side != side: return _fail("Select one of your own towers.")
	players[side].money += Rules.sell_value(tower.invested)
	towers.erase(tower)
	tower.node.queue_free()
	_event({"type": "sell", "to": tower.position, "side": side})
	return true

func cycle_target(side: int, id: int) -> void:
	var tower := get_tower(id)
	if tower.is_empty() or tower.side != side or phase == "ended": return
	tower.target = Rules.TARGETS[(Rules.TARGETS.find(tower.target) + 1) % Rules.TARGETS.size()]

func buy_research(side: int, kind: String) -> bool:
	if side not in [0,1] or phase == "ended" or not Rules.RESEARCH.has(kind) or research[side][kind] >= Rules.MAX_LEVEL: return _fail("Research is already at its maximum level.")
	var cost: int = Rules.research_cost(kind, research[side][kind])
	if not _pay(side, cost): return false
	research[side][kind] += 1
	if kind == "economy":
		players[side].income = (8.0 + research[side].economy * 3.0) * (Rules.AI_INCOME_MULTIPLIERS[difficulty] if side == 1 else 1.0)
	if kind == "fortify":
		for tower in towers:
			if tower.side == side: _refit(tower)
	_event({"type": "message", "text": "%s research upgraded" % Rules.RESEARCH[kind].name, "side": side})
	return true

func skip_prep() -> void:
	if phase != "prep": return
	prep_remaining = 0.0
	phase = "battle"
	_event({"type": "message", "text": "Battle started! Build defenses and send troops.", "side": -1})

func step(dt: float) -> void:
	if phase == "ended" or dt <= 0: return
	# Public callers can advance long intervals without tunneling combatants.
	var remaining := dt
	while remaining > 0.00001 and phase != "ended":
		var tick := minf(remaining, 0.05)
		_tick(tick)
		remaining -= tick

func _tick(dt: float) -> void:
	if phase == "battle":
		elapsed += dt
		# Snap frame-time rounding at 10:00 before the AI takes its turn.
		if absf(elapsed - Rules.SUDDEN_DEATH_TIME) < 1e-7:
			elapsed = Rules.SUDDEN_DEATH_TIME
		for side in range(2):
			players[side].money = minf(9999.0, players[side].money + players[side].income * dt)
	if ai_enabled:
		ai.step(self, dt)
		ai_status = ai.status
	if phase == "prep":
		prep_remaining -= dt
		if prep_remaining <= 0: skip_prep()
		return
	# Troops step in spawn order, so the lane queue is first come, first served.
	for troop in troops.duplicate():
		troop.tick(dt)
	_update_bases(dt)
	if players[0].health <= 0 or players[1].health <= 0:
		_finish(2 if players[0].health <= 0 and players[1].health <= 0 else (1 if players[0].health <= 0 else 0))
		return

## Creates a troop node; it enters the lane at once if its spawn cell is free,
## otherwise it waits at its base (first come, first served).
func _spawn(side: int, kind: String) -> bool:
	if side not in [0, 1] or not Rules.TROOPS.has(kind) or troop_counts(side) >= 60: return false
	_id += 1
	var troop: Node3D = troop_scenes[kind].instantiate()
	world.add_child(troop)
	troop.setup(lane, _id, side, kind, Rules.army_multiplier(research[side].army))
	troop.health.damaged.connect(_on_troop_damaged)
	troop.health.died.connect(_on_troop_died.bind(troop))
	troop.attacked.connect(_on_troop_attacked)
	troop.attacked_base.connect(_on_troop_attacked_base)
	troop.find_tower = _enemy_tower_near
	troops.append(troop)
	_event({"type": "spawn", "to": troop.position, "side": side})
	return true

func _on_troop_attacked(troop: Node3D, at: Vector3) -> void:
	_event({"type": "shot", "from": troop.position, "to": at, "side": troop.side, "kind": troop.kind, "source_type": "troop"})

func _on_troop_attacked_base(troop: Node3D, amount: float) -> void:
	var enemy: int = 1 - troop.side
	players[enemy].health = maxf(0.0, players[enemy].health - amount)
	players[troop.side].damage += amount
	_event({"type": "shot", "from": troop.position, "to": board.base_position(enemy) + Vector3.UP * 2.0, "side": troop.side, "kind": troop.kind, "source_type": "troop"})

func _update_bases(dt: float) -> void:
	for side in range(2):
		_base_timers[side] -= dt
		if _base_timers[side] > 0: continue
		var nearest := BASE_REACH + 1
		var target: Node3D = null
		for troop in troops:
			if not troop.is_in_group(Rules.TEAM_GROUPS[1 - side]): continue
			var distance: int = lane.steps_to_enemy_base(troop.side, troop.cell_index)
			if distance < nearest:
				nearest = distance
				target = troop
		if target == null: continue
		_base_timers[side] = 1.0
		_event({"type": "shot", "from": board.base_position(side) + Vector3.UP * 3.2, "to": target.position, "side": side, "kind": "base", "source_type": "base"})
		target.health.take_damage(8.0, {"side": side})

## Raises a tower's max health to its level and Fortify research, keeping the
## damage it has taken.
func _refit(tower: Dictionary) -> void:
	var hp: float = Rules.tower_stats(tower.kind, tower.level).hp * (1.0 + research[tower.side].fortify * 0.2)
	tower.node.health.set_health(tower.hp + hp - tower.max_hp, hp)

func _on_tower_fired(tower: Dictionary) -> void:
	_event({"type": "fired", "side": tower.side, "kind": tower.kind, "source_type": "tower"})

func _on_tower_died(_source: Variant, tower: Dictionary) -> void:
	if not towers.has(tower): return
	towers.erase(tower)
	tower.node.queue_free()
	_event({"type": "death", "to": tower.position, "side": tower.side})

## The nearest enemy tower node within `reach` of `at`, or null. Troops are
## given this to find towers, so they never see the match itself.
func _enemy_tower_near(side: int, at: Vector3, reach: float) -> Node3D:
	var found: Node3D = null
	var nearest := reach
	for tower in towers:
		var distance := _distance(at, tower.position)
		if tower.side != side and distance <= nearest:
			nearest = distance
			found = tower.node
	return found

## Damage per shot including Fortify research.
func tower_damage(tower: Dictionary) -> float:
	return Rules.tower_stats(tower.kind, tower.level).damage * (1.0 + research[tower.side].fortify * 0.1)

## How much `tower` wants to shoot `troop`; the highest score is the target.
## First = furthest along its lane, Strongest = most HP, Nearest = closest.
func target_score(tower: Dictionary, troop: Node3D) -> float:
	match tower.target:
		"Strongest": return troop.health.health
		"Nearest": return -_distance(tower.position, troop.position)
	return troop.progress()

## Credits the tower whose projectile hurt a troop.
func _on_troop_damaged(amount: float, source: Variant) -> void:
	var tower := _source_tower(source)
	if not tower.is_empty(): tower.damage_done += amount

func _on_troop_died(source: Variant, troop: Node3D) -> void:
	if not troops.has(troop): return
	troops.erase(troop)
	lane.remove(troop)
	troop.queue_free()
	var attacker: int = source.side if source != null else 1 - troop.side
	players[attacker].money += Rules.TROOPS[troop.kind].bounty
	players[attacker].kills += 1
	var tower := _source_tower(source)
	if not tower.is_empty(): tower.kills += 1
	_event({"type": "death", "to": troop.position, "side": troop.side})

func _source_tower(source: Variant) -> Dictionary:
	if source == null: return {}
	var id: Variant = source.get("tower_id")
	return get_tower(int(id)) if id != null else {}

func can_afford(side: int, cost: float) -> bool:
	# Frame-by-frame income can leave an exact purchase price a few bits short.
	return players[side].money + 1e-9 >= cost

func _pay(side: int, cost: float) -> bool:
	if not can_afford(side, cost): return _fail("Not enough money.")
	players[side].money = maxf(0.0, players[side].money - cost)
	players[side].spent += cost
	last_error = ""
	return true

func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

func _event(value: Dictionary) -> void:
	if events.size() < 512: events.append(value)

func _fail(text: String) -> bool:
	last_error = text
	return false

func _finish(result: int) -> void:
	if phase == "ended": return
	phase = "ended"
	winner = result
	_event({"type": "ended", "text": "Draw" if result == 2 else ("Victory" if result == 0 else "Defeat"), "side": result})
