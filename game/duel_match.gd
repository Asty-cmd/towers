extends RefCounted
## Match authority (the Model in MVC). The scene presents this state; all
## purchases use this one API. Where things are on the battlefield is the
## injected board's job (level/board.gd): the match asks it which cells each
## side may build on, where troops spawn, where they walk next and where the
## bases stand, so a repainted or swapped level needs no change here.
const Rules = preload("res://game/duel_rules.gd")
const Brain = preload("res://game/duel_ai.gd")
## Heights above the board surface for model positions.
const TROOP_HEIGHT := 0.5
const TOWER_HEIGHT := 1.5
## The Board (a GridMap) this match is played on. Passed in, never looked up,
## so tests choose the level (dependency injection).
var board: Node
var players: Array = []
var towers: Array = []
var troops: Array = []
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
var _spawn_columns: Array[int] = [0, 0]
const FORMATION_OFFSETS: Array[float] = [0.0, -0.9, 0.9]

func _init(level: Node, mode: int = 0, seed_value: int = randi()) -> void:
	assert(level != null and level.has_method("pad_owner"), "A match needs a Board to play on.")
	board = level
	difficulty = clampi(mode, 0, Rules.DIFFICULTIES.size() - 1)
	for side in range(2):
		players.append({"money": 500.0, "health": 500.0, "max_health": 500.0, "income": 8.0, "kills": 0, "sent": 0, "damage": 0.0, "spent": 0.0, "built": 0})
	players[1].income *= Rules.AI_INCOME_MULTIPLIERS[difficulty]
	ai = Brain.new(difficulty, seed_value)

func is_sudden_death() -> bool:
	return phase == "battle" and elapsed >= Rules.SUDDEN_DEATH_TIME

func can_build(side: int, cell: Vector2i) -> bool:
	if side not in [0, 1] or phase == "ended" or is_sudden_death(): return false
	# The painted level decides where each side may build; lane tiles never are pads.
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
	towers.append({"id": _id, "side": side, "kind": kind, "cell": cell, "position": position, "hp": hp, "max_hp": hp, "level": 1, "target": "First", "kills": 0, "damage_done": 0.0, "invested": int(stats.cost), "cooldown": 0.25})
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

func get_troop(id: int) -> Dictionary:
	for troop in troops:
		if troop.id == id: return troop
	return {}

## True while tower and projectile nodes should be running.
func combat_active() -> bool:
	return phase == "battle" and time_scale > 0.0

## A tower's projectile touched troop `troop_id`. The projectile says what it
## carries (`hit` from Projectile.payload(): side, tower_id, damage, and
## optional splash / slow / slow_time set by its modifiers); the match applies
## it and keeps score. Returns false when the hit no longer counts (the troop
## is gone or the battle is not running) so the projectile can fly on.
func apply_hit(troop_id: int, hit: Dictionary) -> bool:
	var target := get_troop(troop_id)
	if target.is_empty() or target.hp <= 0 or phase != "battle": return false
	var side: int = hit.side
	var damage: float = hit.damage
	var tower := get_tower(int(hit.get("tower_id", -1))) # may be sold or destroyed mid-flight
	if float(hit.get("slow", 0.0)) > 0.0:
		target.slow = float(hit.get("slow_time", 2.0))
		target.slow_factor = 1.0 - float(hit.slow)
	var victims: Array = [target]
	var splash := float(hit.get("splash", 0.0))
	if splash > 0.0:
		var impact: Vector3 = target.position
		_event({"type": "explosion", "from": tower.get("position", impact), "to": impact, "side": side})
		victims = troops.filter(func(troop: Dictionary) -> bool: return troop.side != side and _distance(troop.position, impact) <= splash)
	for troop in victims:
		if not tower.is_empty(): tower.damage_done += minf(troop.hp, damage)
		if _damage_troop(troop, damage, side) and not tower.is_empty(): tower.kills += 1
	return true

func troop_counts(side: int) -> int:
	var count := 0
	for troop in troops:
		if troop.side == side: count += 1
	return count

func upgrade_tower(side: int, id: int) -> bool:
	var tower := get_tower(id)
	if phase == "ended" or tower.is_empty() or tower.side != side or tower.level >= 3: return _fail("Select one of your towers below level 3.")
	var cost: int = Rules.upgrade_cost(tower.kind, tower.level)
	if not _pay(side, cost): return false
	tower.level += 1
	tower.invested += cost
	var hp: float = Rules.tower_stats(tower.kind, tower.level).hp * (1.0 + research[side].fortify * 0.2)
	tower.hp += hp - tower.max_hp
	tower.max_hp = hp
	_event({"type": "upgrade", "to": tower.position, "side": side})
	return true

func sell_tower(side: int, id: int) -> bool:
	var tower := get_tower(id)
	if phase == "ended" or tower.is_empty() or tower.side != side: return _fail("Select one of your own towers.")
	players[side].money += floor(tower.invested * 0.7)
	towers.erase(tower)
	_event({"type": "sell", "to": tower.position, "side": side})
	return true

func cycle_target(side: int, id: int) -> void:
	var tower := get_tower(id)
	if tower.is_empty() or tower.side != side or phase == "ended": return
	tower.target = Rules.TARGETS[(Rules.TARGETS.find(tower.target) + 1) % Rules.TARGETS.size()]

func buy_research(side: int, kind: String) -> bool:
	if side not in [0,1] or phase == "ended" or not Rules.RESEARCH.has(kind) or research[side][kind] >= 3: return _fail("Research is already at its maximum level.")
	var cost: int = Rules.research_cost(kind, research[side][kind])
	if not _pay(side, cost): return false
	research[side][kind] += 1
	if kind == "economy":
		players[side].income = (8.0 + research[side].economy * 3.0) * (Rules.AI_INCOME_MULTIPLIERS[difficulty] if side == 1 else 1.0)
	if kind == "fortify":
		for tower in towers:
			if tower.side != side: continue
			var hp: float = Rules.tower_stats(tower.kind, tower.level).hp * (1.0 + research[side].fortify * 0.2)
			tower.hp += hp - tower.max_hp
			tower.max_hp = hp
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
	_update_towers(dt)
	_update_troops(dt)
	_update_bases(dt)
	if players[0].health <= 0 or players[1].health <= 0:
		_finish(2 if players[0].health <= 0 and players[1].health <= 0 else (1 if players[0].health <= 0 else 0))
		return

func _spawn(side: int, kind: String) -> bool:
	# Every purchase enters immediately; preparation still holds movement.
	if side not in [0, 1] or not Rules.TROOPS.has(kind) or troop_counts(side) >= 60: return false
	var column: int = _spawn_columns[side]
	_spawn_columns[side] = (column + 1) % FORMATION_OFFSETS.size()
	var stats: Dictionary = Rules.troop_stats(kind)
	var multiplier: float = 1.0 + research[side].army * 0.15
	_id += 1
	var hp: float = stats.hp * multiplier
	var position: Vector3 = board.spawn_location(side, FORMATION_OFFSETS[column]) + Vector3.UP * TROOP_HEIGHT
	troops.append({"id": _id, "side": side, "kind": kind, "column": column, "position": position, "hp": hp, "max_hp": hp, "damage": stats.damage * multiplier, "speed": stats.speed, "cooldown": 0.1, "slow": 0.0, "slow_factor": 1.0})
	_event({"type": "spawn", "to": position, "side": side})
	return true

func _update_towers(dt: float) -> void:
	for tower in towers.duplicate():
		if tower.hp <= 0: continue
		tower.cooldown = maxf(0.0, tower.cooldown - dt)
		if tower.cooldown > 0: continue
		var stats: Dictionary = Rules.tower_stats(tower.kind, tower.level)
		var target: Dictionary = {}
		var best := -INF
		for troop in troops:
			if troop.side == tower.side or troop.hp <= 0: continue
			if _distance(tower.position, troop.position) > stats.range: continue
			var value := target_score(tower, troop)
			if value > best:
				best = value
				target = troop
		if target.is_empty(): continue
		tower.cooldown = stats.interval
		var damage := tower_damage(tower)
		_event({"type": "shot", "from": tower.position + Vector3.UP * 1.0, "to": target.position, "side": tower.side, "kind": tower.kind, "source_type": "tower"})
		var impact: Vector3 = target.position
		if stats.splash > 0:
			_event({"type": "explosion", "from": tower.position, "to": impact, "side": tower.side})
			for troop in troops.duplicate():
				if troop.side != tower.side and _distance(troop.position, impact) <= stats.splash:
					tower.damage_done += minf(troop.hp, damage)
					if _damage_troop(troop, damage, tower.side): tower.kills += 1
		else:
			if stats.slow > 0:
				target.slow = 2.0
				target.slow_factor = 1.0 - stats.slow
			tower.damage_done += minf(target.hp, damage)
			if _damage_troop(target, damage, tower.side): tower.kills += 1

func _update_troops(dt: float) -> void:
	for troop in troops.duplicate():
		if troop.hp <= 0: continue
		var stats: Dictionary = Rules.TROOPS[troop.kind]
		var side: int = troop.side
		troop.cooldown = maxf(0.0, troop.cooldown - dt)
		troop.slow = maxf(0.0, troop.slow - dt)
		var target: Dictionary = {}
		var target_type := ""
		var nearest := INF
		# Sappers deliberately choose structures before troops.
		if troop.kind == "sapper":
			for tower in towers:
				var dist := _distance(troop.position, tower.position)
				if tower.side != side and dist <= stats.structure_range and dist < nearest:
					target = tower
					target_type = "tower"
					nearest = dist
		if target.is_empty():
			for enemy in troops:
				var dist := _distance(troop.position, enemy.position)
				if enemy.side != side and enemy.hp > 0 and dist <= stats.range and dist < nearest:
					target = enemy
					target_type = "troop"
					nearest = dist
		if target.is_empty():
			for tower in towers:
				var dist := _distance(troop.position, tower.position)
				if tower.side != side and dist <= stats.structure_range and dist < nearest:
					target = tower
					target_type = "tower"
					nearest = dist
		if target.is_empty() and _lane_remaining(troop) <= maxf(1.5, stats.range):
			target_type = "base"
		if target_type.is_empty():
			var slow: float = troop.slow_factor if troop.slow > 0 else 1.0
			_advance_troop(troop, troop.speed * dt * slow)
			continue
		if troop.cooldown > 0: continue
		troop.cooldown = stats.interval
		var damage: float = troop.damage
		if target_type == "base":
			players[1 - side].health = maxf(0.0, players[1 - side].health - damage)
			players[side].damage += damage
			_event({"type": "shot", "from": troop.position, "to": board.base_position(1 - side) + Vector3.UP * 2.0, "side": side, "kind": troop.kind, "source_type": "troop"})
		else:
			_event({"type": "shot", "from": troop.position, "to": target.position, "side": side, "kind": troop.kind, "source_type": "troop"})
			if target_type == "troop": _damage_troop(target, damage, side)
			else: _damage_tower(target, damage * stats.tower_mult, side)

func _spacing(kind: String, other_kind: String) -> float:
	return 1.5 if kind == "hulk" or other_kind == "hulk" else 1.05

## Progress is measured along the troop's lane (board.distance_along), so the
## same spacing rule works on straight and winding lanes.
func _advance_troop(troop: Dictionary, amount: float) -> void:
	var side: int = troop.side
	var progress: float = board.distance_along(side, troop.position)
	var next_progress := progress + amount
	for ally in troops:
		if ally.side != side or ally.id == troop.id or ally.column != troop.column: continue
		var ally_progress: float = board.distance_along(side, ally.position)
		if ally_progress > progress + 0.001:
			next_progress = minf(next_progress, ally_progress - _spacing(troop.kind, ally.kind))
	# Ranged troops can still fire when a front-line ally prevents movement.
	_walk(troop, maxf(0.0, next_progress - progress))

## Moves a troop `distance` along its lane, one board waypoint at a time.
func _walk(troop: Dictionary, distance: float) -> void:
	var lateral: float = FORMATION_OFFSETS[troop.column]
	while distance > 0.00001:
		var waypoint: Vector3 = board.next_location(troop.side, troop.position, lateral) + Vector3.UP * TROOP_HEIGHT
		var to_waypoint: Vector3 = waypoint - troop.position
		var gap := to_waypoint.length()
		if gap < 0.00001: return # standing on the enemy base cell
		var stride := minf(distance, gap)
		troop.position += to_waypoint / gap * stride
		distance -= stride

## How far a troop still has to walk along its lane to reach the enemy base.
func _lane_remaining(troop: Dictionary) -> float:
	var side: int = troop.side
	return board.distance_along(side, board.base_position(1 - side)) - board.distance_along(side, troop.position)

func _update_bases(dt: float) -> void:
	for side in range(2):
		_base_timers[side] -= dt
		if _base_timers[side] > 0: continue
		var nearest := 6.0
		var target: Dictionary = {}
		for troop in troops:
			if troop.side == side: continue
			var distance := _lane_remaining(troop)
			if distance < nearest:
				nearest = distance
				target = troop
		if target.is_empty(): continue
		_base_timers[side] = 1.0
		_event({"type": "shot", "from": board.base_position(side) + Vector3.UP * 3.2, "to": target.position, "side": side, "kind": "base", "source_type": "base"})
		_damage_troop(target, 8.0, side)

## Damage per shot including Fortify research.
func tower_damage(tower: Dictionary) -> float:
	return Rules.tower_stats(tower.kind, tower.level).damage * (1.0 + research[tower.side].fortify * 0.1)

## How much `tower` wants to shoot `troop`; the highest score is the target.
## First = furthest along its lane, Strongest = most HP, Nearest = closest.
func target_score(tower: Dictionary, troop: Dictionary) -> float:
	match tower.target:
		"Strongest": return troop.hp
		"Nearest": return -_distance(tower.position, troop.position)
	return board.distance_along(troop.side, troop.position)

func _damage_troop(troop: Dictionary, amount: float, attacker: int) -> bool:
	if troop.hp <= 0: return false
	troop.hp -= amount
	if troop.hp > 0: return false
	troops.erase(troop)
	players[attacker].money += Rules.TROOPS[troop.kind].bounty
	players[attacker].kills += 1
	_event({"type": "death", "to": troop.position, "side": troop.side})
	return true

func _damage_tower(tower: Dictionary, amount: float, attacker: int) -> void:
	if tower.hp <= 0: return
	var dealt := minf(tower.hp, amount)
	tower.hp -= amount
	players[attacker].money += dealt * 0.025
	players[attacker].damage += dealt
	if tower.hp > 0: return
	towers.erase(tower)
	players[attacker].money += int(Rules.TOWERS[tower.kind].cost * 0.2)
	_event({"type": "death", "to": tower.position, "side": tower.side})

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
