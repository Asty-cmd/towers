extends RefCounted
## Every AI decision uses the same purchase APIs and balance as the player.
var rng := RandomNumberGenerator.new()
var timer := 0.0
var difficulty := 1
var status := "Preparing defenses"
var placement_order: Array[Vector2i] = [Vector2i(4,1), Vector2i(2,-1), Vector2i(6,-1), Vector2i(3,2), Vector2i(5,-2), Vector2i(1,1), Vector2i(7,2), Vector2i(4,-3), Vector2i(6,3)]

func _init(mode: int = 1, seed_value: int = 42) -> void:
	difficulty = clampi(mode, 0, 2)
	rng.seed = seed_value

func step(match_state: RefCounted, dt: float) -> void:
	timer -= dt
	if timer > 0: return
	timer = [2.2, 1.25, 0.65][difficulty]
	var m = match_state
	if m.phase == "ended": return
	var own: Array = []
	var incoming := 0
	var enemy_towers := 0
	var enemy_splash := 0
	for tower in m.towers:
		if tower.side == 1: own.append(tower)
		else:
			enemy_towers += 1
			if tower.kind == "cannon": enemy_splash += 1
	for troop in m.troops:
		if troop.side == 0 and troop.position.x > 0: incoming += 1
	if m.phase == "prep":
		status = "Preparing defenses and an opening squad"
		if own.size() < 3 + difficulty:
			_build(m, own, ["sentry", "cannon", "frost", "sniper", "sentry"][own.size()])
		elif m.research[1].economy == 0 and m.players[1].money >= 150:
			m.buy_research(1, "economy")
		elif m.queues[1].size() < 5 + difficulty * 2:
			m.send_troop(1, "soldier")
		return
	if incoming >= 3 or own.size() < 3:
		status = "Reinforcing against your attack"
		if own.size() < 7 and m.players[1].money >= 110:
			_build(m, own, "cannon" if incoming > 4 else "sentry")
		elif incoming > 6: m.use_ability(1, "barrage")
	if m.players[1].health < 380: m.use_ability(1, "repair")
	if m.troop_counts(1) >= 5: m.use_ability(1, "rally")
	if difficulty >= 1 and m.players[1].money > 180:
		if m.research[1].economy < 2 and m.elapsed < 100:
			if m.buy_research(1, "economy"): return
		elif m.research[1].army < 3:
			if m.buy_research(1, "army"): return
		for tower in own:
			if tower.level < 3 and m.upgrade_tower(1, tower.id): return
	if m.players[1].money < 25: return
	status = "Sending a mixed attack"
	var kind := "soldier"
	var roll := rng.randf()
	if enemy_towers >= 3 and roll < 0.35:
		kind = "sapper"
		status = "Sappers are targeting your towers"
	elif roll < 0.28 + enemy_splash * 0.08:
		kind = "hulk"
	elif roll < 0.55: kind = "ranger" if difficulty > 0 else "soldier"
	elif roll < 0.72: kind = "runner"
	if not m.send_troop(1, kind): m.send_troop(1, "soldier")
	if difficulty == 2 and m.players[1].money > 80: m.send_troop(1, "soldier", 2)

func _build(m: RefCounted, own: Array, kind: String) -> bool:
	for cell in placement_order:
		if m.can_build(1, cell) and m.buy_tower(1, kind, cell): return true
	return false
