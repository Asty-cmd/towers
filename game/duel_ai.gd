extends RefCounted
## All difficulties share one decision per game second. The match handles payment.
const Rules = preload("res://game/duel_rules.gd")

var rng := RandomNumberGenerator.new()
var timer := 0.0
var difficulty := 0
var status := "Waiting"

func _init(mode: int = 0, seed_value: int = randi()) -> void:
	difficulty = clampi(mode, 0, Rules.DIFFICULTIES.size() - 1)
	rng.seed = seed_value

func step(match_state: RefCounted, dt: float) -> void:
	if dt <= 0 or match_state.phase == "ended":
		return
	timer += dt
	# Keep the fractional second across frames and playback speeds.
	while timer >= 1.0 - 1e-9:
		timer -= 1.0
		_decide(match_state)

func _decide(m: RefCounted) -> void:
	var own_towers: Array[Dictionary] = []
	for tower in m.towers:
		if tower.side == 1:
			own_towers.append(tower)

	status = "Waiting"
	var roll := rng.randi_range(0, 99)
	var build_cutoff := 30 if own_towers.size() >= 5 else 40
	if roll < 20:
		var kind: String = _pick(Rules.RESEARCH.keys())
		if m.buy_research(1, kind):
			status = "Researched %s" % Rules.RESEARCH[kind].name
	elif roll < build_cutoff:
		if m.is_sudden_death():
			return
		var kind: String = _pick(Rules.TOWERS.keys())
		if _build(m, own_towers, kind):
			status = "Built %s" % Rules.TOWERS[kind].name
	elif roll < 50:
		if not own_towers.is_empty():
			var tower: Dictionary = _pick(own_towers)
			if m.upgrade_tower(1, tower.id):
				status = "Upgraded %s" % Rules.TOWERS[tower.kind].name
	elif roll < 80:
		var kind: String = _pick(Rules.TROOPS.keys())
		if m.send_troop(1, kind):
			status = "Sent %s" % Rules.TROOPS[kind].name

func _pick(choices: Array) -> Variant:
	return choices[rng.randi_range(0, choices.size() - 1)]

func _build(m: RefCounted, own_towers: Array[Dictionary], kind: String) -> bool:
	# The bot must afford its choice before it can sell a tower to make room.
	if not m.can_afford(1, Rules.TOWERS[kind].cost):
		return false
	if own_towers.size() == Rules.TOWER_LIMIT:
		var weakest := own_towers[0]
		for tower in own_towers:
			if tower.hp / tower.max_hp < weakest.hp / weakest.max_hp:
				weakest = tower
		if not m.sell_tower(1, weakest.id):
			return false

	var cells: Array[Vector2i] = []
	for x in range(1, Rules.GRID_HALF_SIZE.x + 1):
		for y in range(-Rules.GRID_HALF_SIZE.y, Rules.GRID_HALF_SIZE.y + 1):
			var cell := Vector2i(x, y)
			if m.can_build(1, cell):
				cells.append(cell)
	return not cells.is_empty() and m.buy_tower(1, kind, _pick(cells))
