extends SceneTree
const Match = preload("res://game/duel_match.gd")
const Rules = preload("res://game/duel_rules.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	var m = fresh()
	check(m.players[0] == m.players[1], "both sides have identical initial resources")
	check(m.phase == "prep" and m.prep_remaining == 25.0, "25 second preparation")
	check(m.buy_tower(0,"sentry",Vector2i(-3,1)), "original $50 tower purchases")
	check(m.players[0].money == 450, "tower charges original price")
	check(not m.buy_tower(0,"sentry",Vector2i(-3,1)), "occupied tile rejected")
	check(not m.buy_tower(0,"sentry",Vector2i(3,1)), "opposing territory rejected")
	check(not m.buy_tower(0,"sentry",Vector2i(-3,0)), "route cannot be blocked")
	check(not m.buy_tower(0,"sentry",Vector2i(-8,1)), "outside grid rejected")
	check(m.buy_tower(1,"sentry",Vector2i(3,1)) and m.players[1].money == 450, "AI pays same tower price")
	check(m.send_troop(0,"soldier") and m.players[0].money == 440, "original $10 troop purchases")
	check(m.troop_counts(0) == 1, "preparation purchases immediately spawn paid troops")
	check(not m.send_troop(0,"soldier",3) and m.players[0].money == 440 and m.troop_counts(0) == 1, "batch orders are rejected without charge")
	check(m.send_troop(0,"soldier") and m.send_troop(0,"soldier") and m.players[0].money == 420, "successive one-troop purchases have no cooldown")
	m.players[0].money = 9
	check(not m.send_troop(0,"soldier") and m.troop_counts(0) == 3, "insufficient funds do not create units")
	m.players[0].money = 1000
	var id: int = m.towers[0].id
	var paid: float = m.players[0].money
	check(not m.upgrade_tower(1,id), "opponent cannot upgrade player tower")
	check(m.upgrade_tower(0,id) and m.towers[0].level == 2, "tower upgrades level two")
	check(m.players[0].money == paid-Rules.upgrade_cost("sentry",1), "upgrade price matches catalog")
	check(m.upgrade_tower(0,id) and m.towers[0].level == 3, "tower upgrades level three")
	check(not m.upgrade_tower(0,id), "upgrade cap enforced")
	m.cycle_target(0,id)
	check(m.get_tower(id).target == "Strongest", "target priority cycles")
	var investment: int = m.towers[0].invested
	paid = m.players[0].money
	check(m.sell_tower(0,id) and m.players[0].money == paid+floor(investment*.7), "selling returns70 percent investment")
	check(m.can_build(0,Vector2i(-3,1)), "sold tile reusable")
	check(m.buy_research(0,"economy") and m.players[0].income == 11, "income research works")
	check(m.buy_research(0,"army"), "army research purchase")
	m.skip_prep()
	m.step(0.1)
	check(m.phase == "battle" and not m.troops.is_empty(), "combat begins with existing preparation troops")
	m.send_troop(0,"soldier")
	check(m.troops[-1].max_hp > Rules.TROOPS.soldier.hp, "army research affects newly deployed units")
	var x: float = m.troops[0].position.x
	m.step(0.1)
	check(m.troops[0].position.x > x, "player troops advance toward enemy base")
	check(m.send_troop(1,"runner"), "AI sends purchased troops")
	m.step(0.1)
	var enemy: Dictionary = m.troops[-1]
	x = enemy.position.x
	m.step(0.1)
	check(enemy.position.x < x, "AI troops advance toward player base")
	paid = m.players[0].money
	m.step(1.0)
	check(m.players[0].money >= paid+10.99, "continuous income accrues during battle")
	# All troop and tower varieties operate in a finite, complete combat match.
	for kind: String in Rules.TROOPS:
		var stats: Dictionary = Rules.troop_stats(kind)
		check(stats.hp > 0 and stats.damage > 0 and stats.speed > 0, "troop stats valid "+kind)
	for kind: String in Rules.TOWERS:
		check(Rules.tower_stats(kind,3).damage > Rules.TOWERS[kind].damage, "upgraded tower stats "+kind)
	m = fresh()
	m.buy_tower(0,"sentry",Vector2i(-2,1))
	m.skip_prep()
	m._spawn(1,"hulk")
	m.troops[0].position = Vector3(-2,0.5,0)
	var hp: float = m.troops[0].hp
	m.step(1)
	check(m.troops[0].hp < hp, "towers attack incoming opposing troops")
	m = fresh()
	m.buy_tower(0,"sentry",Vector2i(-2,1))
	m.skip_prep()
	m._spawn(1,"sapper")
	m.troops[0].position = Vector3(-2,0.5,0)
	hp = m.towers[0].hp
	m.step(1.7)
	check(m.towers.is_empty() or m.towers[0].hp < hp, "sappers damage towers")
	m = fresh()
	m.skip_prep()
	m._spawn(0,"hulk")
	m.troops[0].position = Vector3(17,0.5,0)
	m.step(0.3)
	check(m.players[1].health < 500, "troops damage opposing base")
	m.players[1].health = 1
	m.step(2)
	check(m.phase == "ended" and m.winner == 0, "base destruction ends match with correct winner")
	check(not m.send_troop(0,"soldier") and not m.buy_tower(0,"sentry",Vector2i(-3,1)), "ended match rejects purchases")
	m = fresh()
	m.skip_prep()
	m.players[0].health = 300
	m.players[1].health = 450
	for checkpoint in [180.0, 240.0, 600.0]:
		m.step(checkpoint - m.elapsed + 0.05)
		check(m.phase == "battle" and m.winner == -1, "no automatic match end after " + str(checkpoint) + " seconds")
		check(m.players[0].health == 300 and m.players[1].health == 450, "elapsed time never reduces base health")
		paid = m.players[0].money
		m.step(1)
		check(absf(m.players[0].money - paid - 8) < 0.001, "income stays normal beyond old time limit")
	m = fresh()
	m.players[0].money = 10000
	for index in range(60): m.send_troop(0,"soldier")
	paid = m.players[0].money
	check(m.troop_counts(0) == 60 and not m.send_troop(0,"soldier") and m.players[0].money == paid, "live troop capacity rejects the61st order without charge")
	# The AI buys both kinds of unit; it cannot obtain free initial defenses.
	m = Match.new(0,42)
	m.step(25.5)
	check(m.players[1].built >= 3 and m.players[1].sent >= 3, "AI prepares both towers and troops")
	check(m.players[1].spent > 0 and m.players[1].money < 500, "AI purchases consume real money")
	for index in range(2400):
		m.step(0.1)
		m.events.clear()
		if m.phase == "ended": break
	check(m.phase == "ended" and m.winner == 1, "AI attacks and defeats an undefended base")
	check(m.towers.size() <= 36 and m.troops.size() <= 120, "match entity counts remain bounded")
	_sending_tests()
	_formation_tests()
	_strategy_test()
	_difficulty_tests()
	_policy_and_catalog_tests()
	print("DUEL RULES: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks, ", failures, " failures)")
	quit(0 if failures == 0 else 1)

func fresh() -> RefCounted:
	var m = Match.new(0,42)
	m.ai_enabled = false
	return m

func _sending_tests() -> void:
	for side in range(2):
		var m = fresh()
		m.skip_prep()
		for index in range(3):
			check(m.send_troop(side,"soldier"), "same-kind orders accepted immediately for side " + str(side))
		check(m.troop_counts(side) == 3, "troops enter immediately without deployment cooldown")
		check(m.players[side].money == 470, "each immediate order charges exactly one troop")
		check(m.send_troop(side,"soldier") and m.troop_counts(side) == 4, "occupied entrance still spawns troop immediately")
		check(m.players[side].money == 460 and m.players[side].sent == 4, "immediate troop charges one price and one sent count")
		m.players[side].money = 10000
		for index in range(56): m.send_troop(side,"soldier")
		var paid: float = m.players[side].money
		check(m.troop_counts(side) == 60 and not m.send_troop(side,"soldier") and m.players[side].money == paid, "both sides cap live troops without a paid queue")

func _formation_tests() -> void:
	var m = fresh()
	for index in range(3): check(m._spawn(0,"soldier"), "formation entrance accepts three columns")
	check(m.troops[0].position.z != m.troops[1].position.z and m.troops[1].position.z != m.troops[2].position.z, "troops occupy distinct formation columns")
	check(m.send_troop(0,"soldier") and m.troop_counts(0) == 4, "fourth preparation troop immediately joins the arena")
	var before: Vector3 = m.troops[3].position
	m.step(1)
	check(m.troops[3].position == before, "preparation holds movement of immediately spawned troops")
	m.skip_prep()
	m.step(0.05)
	var front: Dictionary = m.troops[0]
	var rear: Dictionary = m.troops[3]
	front.kind = "hulk"
	front.position = Vector3(-10,0.5,0)
	rear.position = Vector3(-11.5,0.5,0)
	m._advance_troop(rear,10)
	check(rear.position.x == -11.5, "faster rear unit cannot overlap a Guardian ahead")
	m = fresh()
	m.skip_prep()
	m._spawn(0,"hulk")
	m._spawn(0,"ranger")
	m._spawn(1,"hulk")
	m.troops[0].position = Vector3(0,0.5,0)
	m.troops[1].position = Vector3(-1.5,0.5,0)
	m.troops[2].position = Vector3(2,0.5,0)
	var hp: float = m.troops[2].hp
	m.step(0.3)
	check(m.troops[2].hp < hp, "ranged unit fires from behind a friendly front line")

func _strategy_test() -> void:
	var m = Match.new(0,42)
	m.buy_research(0,"army")
	for index in range(3): m.send_troop(0,"hulk")
	for index in range(4): m.send_troop(0,"sapper")
	for index in range(3): m.send_troop(0,"ranger")
	for index in range(4): m.send_troop(0,"soldier")
	var purchase_timer := 0.0
	var order := ["hulk","sapper","ranger","soldier","soldier"]
	var next := 0
	for frame in range(2700):
		if m.phase == "battle":
			purchase_timer -= 0.1
			if purchase_timer <= 0 and m.send_troop(0,order[next]):
				purchase_timer = 0.7
				next = (next+1)%order.size()
		m.step(0.1)
		m.events.clear()
		if m.phase == "ended": break
	print("STRATEGY SMOKE / winner=",m.winner," hp=",m.players[0].health,"/",m.players[1].health," time=",m.elapsed)
	check(m.phase == "ended" and m.winner == 0, "normal-income combined-arms attack can defeat 200 ELO AI")

func _difficulty_tests() -> void:
	check(Rules.DIFFICULTIES.size() == 5, "five opponent difficulties")
	for mode in range(5):
		var m = Match.new(mode,42)
		m.ai_enabled = false
		check(m.difficulty == mode and m.ai.difficulty == mode, "all five ranks survive model/brain initialization")
		check(m.players[0].money == 500 and m.players[1].money == 500 and m.players[0].health == m.players[1].health, "rank never changes starting money or health")
		check(m.players[0].income == 8 and m.players[1].income == 8 * (mode+1), "rank income multiplier applied once at initialization")
		m.skip_prep()
		var before: float = m.players[1].money
		m.step(1)
		check(absf(m.players[1].money-before-8*(mode+1)) < 0.001, "AI cash accrues at its effective income")
		m.players[0].money = 9000
		m.players[1].money = 9000
		for level in range(1,4):
			var player_before: float = m.players[0].money
			var ai_before: float = m.players[1].money
			check(m.buy_research(0,"economy") and m.buy_research(1,"economy"), "both sides can purchase every economy level")
			check(absf((player_before-m.players[0].money)-(ai_before-m.players[1].money)) < 0.001, "rank never discounts research prices")
			check(m.players[0].income == 8+level*3 and m.players[1].income == (8+level*3)*(mode+1), "economy bonus receives the rank multiplier exactly once")
		before = m.players[1].money
		m.step(1)
		check(absf(m.players[1].money-before-17*(mode+1)) < 0.001, "maximum researched AI income is17through85")
		for side in range(2):
			before = m.players[side].money
			check(m.send_troop(side,"soldier") and m.players[side].money == before-10, "troop prices remain identical across all ranks")

func _policy_snapshot(m: RefCounted) -> String:
	var buildings: Array = []
	for tower in m.towers:
		buildings.append([tower.kind,tower.cell.x,tower.cell.y,tower.level])
	var army: Array = []
	for troop in m.troops: army.append([troop.kind,troop.side])
	return JSON.stringify([buildings,army,m.research,m.players[1].spent,m.ai.status])

func _policy_and_catalog_tests() -> void:
	var models: Array = []
	for mode in range(5): models.append(Match.new(mode,42))
	var same_policy := true
	for decision in range(20):
		for m in models:
			m.players[1].money = 9999
			m.ai.step(m,0.65)
			if not is_equal_approx(m.ai.timer,0.65): same_policy = false
		var baseline := _policy_snapshot(models[0])
		for m in models:
			if _policy_snapshot(m) != baseline: same_policy = false
	check(same_policy, "all ranks make identical preparation decisions and use Veteran cadence with equal resources")
	check(models[0].players[1].built == 5 and models[0].troop_counts(1) == 9, "all ranks prepare five towers and nine troops")
	var seen_towers: Dictionary = {}
	for tower in models[0].towers: seen_towers[tower.kind] = true
	check(seen_towers.size() == Rules.TOWERS.size(), "AI purchases every tower type")
	for m in models:
		m.skip_prep()
		m.elapsed = 120
		for x in [-1,-2,-3]: m.buy_tower(0,"cannon",Vector2i(x,1))
	var seen_troops: Dictionary = {}
	for decision in range(250):
		for m in models:
			m.players[1].money = 9999
			m.ai.step(m,0.65)
		var baseline := _policy_snapshot(models[0])
		for m in models:
			if _policy_snapshot(m) != baseline: same_policy = false
		for troop in models[0].troops: seen_troops[troop.kind] = true
		for m in models: m.troops.clear()
	check(same_policy, "all ranks make identical battle decisions when resources are equal")
	for kind: String in Rules.RESEARCH:
		check(models[0].research[1][kind] == 3, "AI purchases all three levels of research:"+kind)
	for tower in models[0].towers:
		if tower.side == 1: check(tower.level == 3, "AI upgrades every tower type to levelthree")
	for kind: String in Rules.TROOPS:
		check(seen_troops.has(kind), "AI can purchase troop:"+kind)

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)
