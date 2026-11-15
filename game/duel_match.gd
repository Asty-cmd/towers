extends RefCounted
## Match authority. The scene presents this state; all purchases use this one API.
const Rules = preload("res://game/duel_rules.gd")
const Brain = preload("res://game/duel_ai.gd")
var players: Array = []
var towers: Array = []
var troops: Array = []
var queues: Array = [[], []]
var abilities: Array = [{"rally": 0.0, "barrage": 0.0, "repair": 0.0}, {"rally": 0.0, "barrage": 0.0, "repair": 0.0}]
var research: Array = [{"economy": 0, "army": 0, "fortify": 0}, {"economy": 0, "army": 0, "fortify": 0}]
var send_cooldowns: Array = [{}, {}]
var events: Array = []
var phase := "prep"
var winner := -1
var prep_remaining := 25.0
var elapsed := 0.0
var overtime_remaining := 60.0
var ai_status := "Preparing defenses"
var ai_enabled := true
var last_error := ""
var difficulty := 1
var ai: RefCounted
var _id := 0
var _spawn_timers: Array[float] = [0.0, 0.0]
var _base_timers: Array[float] = [0.0, 0.0]
var _rally_timers: Array[float] = [0.0, 0.0]
var _last_deployment := 0.0
var _spawn_columns: Array[int] = [0, 0]
const FORMATION_OFFSETS: Array[float] = [0.0, -0.9, 0.9]

func _init(mode: int = 1, seed_value: int = 42) -> void:
	difficulty = clampi(mode, 0, 2)
	for side in range(2):
		players.append({"money": 500.0, "health": 500.0, "max_health": 500.0, "income": 8.0, "kills": 0, "sent": 0, "damage": 0.0, "spent": 0.0, "built": 0})
		for kind in Rules.TROOPS: send_cooldowns[side][kind] = 0.0
	ai = Brain.new(difficulty, seed_value)

func can_build(side: int, cell: Vector2i) -> bool:
	if side not in [0, 1] or phase == "ended": return false
	if cell.x < -7 or cell.x > 7 or cell.y < -3 or cell.y > 3 or cell.y == 0: return false
	if (side == 0 and cell.x >= 0) or (side == 1 and cell.x <= 0): return false
	var total := 0
	for tower in towers:
		if tower.cell == cell: return false
		if tower.side == side: total += 1
	return total < 18

func buy_tower(side: int, kind: String, cell: Vector2i) -> bool:
	if not Rules.TOWERS.has(kind) or not can_build(side, cell): return _fail("Build on an empty tile in your own territory. Keep the route clear.")
	var stats: Dictionary = Rules.tower_stats(kind)
	if not _pay(side, stats.cost): return false
	_id += 1
	var hp: float = stats.hp * (1.0 + research[side].fortify * 0.2)
	towers.append({"id": _id, "side": side, "kind": kind, "cell": cell, "position": Vector3(cell.x * 2, 1.5, cell.y * 2), "hp": hp, "max_hp": hp, "level": 1, "target": "First", "kills": 0, "damage_done": 0.0, "invested": int(stats.cost), "cooldown": 0.25})
	players[side].built += 1
	_event({"type": "build", "to": Vector3(cell.x * 2, 1.5, cell.y * 2), "side": side})
	return true

func send_troop(side: int, kind: String, count: int = 1) -> bool:
	if side not in [0, 1] or phase == "ended" or not Rules.TROOPS.has(kind) or count < 1 or count > 5: return _fail("Invalid troop order.")
	if queues[side].size() + count > 30 or troop_counts(side) + queues[side].size() + count > 60: return _fail("Deployment queue full. Let your troops advance.")
	if phase != "prep" and send_cooldowns[side][kind] > 0: return _fail("That troop is still preparing. Try a different unit.")
	var cost: int = int(Rules.TROOPS[kind].cost) * count
	if not _pay(side, cost): return false
	for index in range(count): queues[side].append(kind)
	players[side].sent += count
	_last_deployment = elapsed
	if phase != "prep": send_cooldowns[side][kind] = 0.55 if kind == "soldier" else 1.2
	return true

func get_tower(id: int) -> Dictionary:
	for tower in towers:
		if tower.id == id: return tower
	return {}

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
	if kind == "economy": players[side].income = 8.0 + research[side].economy * 3.0
	if kind == "fortify":
		for tower in towers:
			if tower.side != side: continue
			var hp: float = Rules.tower_stats(tower.kind, tower.level).hp * (1.0 + research[side].fortify * 0.2)
			tower.hp += hp - tower.max_hp
			tower.max_hp = hp
	_event({"type": "message", "text": "%s research upgraded" % Rules.RESEARCH[kind].name, "side": side})
	return true

func use_ability(side: int, kind: String) -> bool:
	if side not in [0,1] or phase not in ["battle", "overtime"] or not Rules.ABILITIES.has(kind) or abilities[side][kind] > 0: return _fail("Ability unavailable or recharging.")
	match kind:
		"rally":
			if troop_counts(side) == 0: return _fail("Deploy troops before rallying them.")
			_rally_timers[side] = 8.0
		"barrage":
			var target: Dictionary = {}
			var nearest := INF
			var base_x := -18.0 if side == 0 else 18.0
			for troop in troops:
				var distance: float = absf(troop.position.x - base_x)
				if troop.side != side and distance < nearest:
					nearest = distance
					target = troop
			if target.is_empty(): return _fail("No enemy troops to bombard.")
			var impact: Vector3 = target.position
			_event({"type": "explosion", "from": impact + Vector3.UP * 12, "to": impact, "side": side})
			for troop in troops.duplicate():
				if troop.side != side and _distance(troop.position, impact) < 4.0: _damage_troop(troop, 65.0, side)
		"repair":
			var useful: bool = players[side].health < players[side].max_health
			for tower in towers:
				if tower.side == side and tower.hp < tower.max_hp: useful = true
			if not useful: return _fail("Your defenses are already at full health.")
			players[side].health = minf(players[side].max_health, players[side].health + 90.0)
			for tower in towers:
				if tower.side == side: tower.hp = minf(tower.max_hp, tower.hp + 35.0)
	abilities[side][kind] = Rules.ABILITIES[kind].cooldown
	_event({"type": "ability", "text": Rules.ABILITIES[kind].name, "side": side, "to": Vector3(-18 if side == 0 else 18, 1, 0)})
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
	for side in range(2):
		for kind in send_cooldowns[side]: send_cooldowns[side][kind] = maxf(0.0, send_cooldowns[side][kind] - dt)
		for kind in abilities[side]: abilities[side][kind] = maxf(0.0, abilities[side][kind] - dt)
		_rally_timers[side] = maxf(0.0, _rally_timers[side] - dt)
	if ai_enabled:
		ai.step(self, dt)
		ai_status = ai.status
	if phase == "prep":
		prep_remaining -= dt
		if prep_remaining <= 0: skip_prep()
		return
	elapsed += dt
	for side in range(2):
		players[side].money = minf(9999.0, players[side].money + players[side].income * dt * (2.0 if phase == "overtime" else 1.0))
		_spawn_timers[side] -= dt
		if _spawn_timers[side] <= 0 and not queues[side].is_empty() and troop_counts(side) < 60:
			if _spawn(side, str(queues[side].front())):
				queues[side].pop_front()
				_spawn_timers[side] = 0.4
	_update_towers(dt)
	_update_troops(dt)
	_update_bases(dt)
	if players[0].health <= 0 or players[1].health <= 0:
		_finish(2 if players[0].health <= 0 and players[1].health <= 0 else (1 if players[0].health <= 0 else 0))
		return
	if elapsed >= 180.0 and phase == "battle":
		phase = "overtime"
		for side in range(2): players[side].health = minf(150.0, players[side].health)
		_event({"type": "message", "text": "SUDDEN DEATH - double income, bases reduced to 150 HP", "side": -1})
	if phase == "overtime":
		overtime_remaining -= dt
		if overtime_remaining <= 0:
			_finish(2 if is_equal_approx(players[0].health, players[1].health) else (0 if players[0].health > players[1].health else 1))
	if elapsed > 60 and elapsed - _last_deployment > 45 and troops.is_empty() and queues[0].is_empty() and queues[1].is_empty():
		_finish(2)

func _spawn(side: int, kind: String) -> bool:
	# Three small formation offsets share the original straight route. Keep a
	# purchased unit queued when every entrance slot is occupied.
	var column := -1
	var start_x := -16.0 if side == 0 else 16.0
	for offset in range(FORMATION_OFFSETS.size()):
		var candidate: int = (_spawn_columns[side] + offset) % FORMATION_OFFSETS.size()
		var clear := true
		for ally in troops:
			if ally.side == side and absf(ally.position.z - FORMATION_OFFSETS[candidate]) < 0.01 and absf(ally.position.x - start_x) < _spacing(kind, ally.kind):
				clear = false
				break
		if clear:
			column = candidate
			break
	if column < 0: return false
	_spawn_columns[side] = (column + 1) % FORMATION_OFFSETS.size()
	var stats: Dictionary = Rules.troop_stats(kind)
	var multiplier: float = 1.0 + research[side].army * 0.15
	_id += 1
	var hp: float = stats.hp * multiplier
	var position := Vector3(start_x, 0.5, FORMATION_OFFSETS[column])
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
			var dist := _distance(tower.position, troop.position)
			if dist > stats.range: continue
			var value: float = -troop.position.x if tower.side == 0 else troop.position.x
			if tower.target == "Strongest": value = troop.hp
			elif tower.target == "Nearest": value = -dist
			if value > best:
				best = value
				target = troop
		if target.is_empty(): continue
		tower.cooldown = stats.interval
		var damage: float = stats.damage * (1.0 + research[tower.side].fortify * 0.1)
		_event({"type": "shot", "from": tower.position + Vector3.UP * 1.0, "to": target.position, "side": tower.side, "kind": tower.kind})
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
		var rally := 1.35 if _rally_timers[side] > 0 else 1.0
		troop.cooldown = maxf(0.0, troop.cooldown - dt * rally)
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
		var enemy_base_x := 18.0 if side == 0 else -18.0
		if target.is_empty() and absf(troop.position.x - enemy_base_x) <= maxf(1.5, stats.range):
			target_type = "base"
		if target_type.is_empty():
			var slow: float = troop.slow_factor if troop.slow > 0 else 1.0
			_advance_troop(troop, troop.speed * dt * rally * slow)
			continue
		if troop.cooldown > 0: continue
		troop.cooldown = stats.interval
		var damage: float = troop.damage
		if target_type == "base":
			players[1 - side].health = maxf(0.0, players[1 - side].health - damage)
			players[side].damage += damage
			_event({"type": "shot", "from": troop.position, "to": Vector3(enemy_base_x, 2, 0), "side": side, "kind": troop.kind})
		else:
			_event({"type": "shot", "from": troop.position, "to": target.position, "side": side, "kind": troop.kind})
			if target_type == "troop": _damage_troop(target, damage, side)
			else: _damage_tower(target, damage * stats.tower_mult, side)

func _spacing(kind: String, other_kind: String) -> float:
	return 1.5 if kind == "hulk" or other_kind == "hulk" else 1.05

func _advance_troop(troop: Dictionary, amount: float) -> void:
	var direction := 1.0 if troop.side == 0 else -1.0
	var progress: float = troop.position.x * direction
	var next_progress := progress + amount
	for ally in troops:
		if ally.side != troop.side or ally.id == troop.id or absf(ally.position.z - troop.position.z) > 0.01: continue
		var ally_progress: float = ally.position.x * direction
		if ally_progress > progress + 0.001:
			next_progress = minf(next_progress, ally_progress - _spacing(troop.kind, ally.kind))
	# Ranged troops can still fire when a front-line ally prevents movement.
	troop.position.x = maxf(progress, next_progress) * direction

func _update_bases(dt: float) -> void:
	for side in range(2):
		_base_timers[side] -= dt
		if _base_timers[side] > 0: continue
		var x := -18.0 if side == 0 else 18.0
		var nearest := 6.0
		var target: Dictionary = {}
		for troop in troops:
			var distance: float = absf(troop.position.x - x)
			if troop.side != side and distance < nearest:
				nearest = distance
				target = troop
		if target.is_empty(): continue
		_base_timers[side] = 1.0
		_event({"type": "shot", "from": Vector3(x, 3.2, 0), "to": target.position, "side": side, "kind": "base"})
		_damage_troop(target, 8.0, side)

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

func _pay(side: int, cost: float) -> bool:
	if players[side].money < cost: return _fail("Not enough money.")
	players[side].money -= cost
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
	_event({"type": "ended", "text": "Ceasefire / draw" if result == 2 else ("Victory" if result == 0 else "Defeat"), "side": result})
