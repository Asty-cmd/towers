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
	check(m.queues[0].size() == 1 and m.troops.is_empty(), "preparation queues paid troops")
	check(m.send_troop(0,"soldier",3) and m.players[0].money == 410, "batch orders charge each unit")
	m.players[0].money = 9
	check(not m.send_troop(0,"soldier") and m.queues[0].size() == 4, "insufficient funds do not create units")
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
	check(m.phase == "battle" and not m.troops.is_empty(), "combat deploys preparation queue")
	check(m.troops[0].max_hp > Rules.TROOPS.soldier.hp, "army research affects newly deployed units")
	var x: float = m.troops[0].position.x
	m.step(0.1)
	check(m.troops[0].position.x > x, "player troops advance toward enemy base")
	check(m.send_troop(1,"runner"), "AI sends purchased troops")
	m.step(0.1)
	var enemy: Dictionary = m.troops[-1]
	x = enemy.position.x
	m.step(0.1)
	check(enemy.position.x < x, "AI troops advance toward player base")
	check(m.use_ability(0,"rally") and m.abilities[0].rally == 45, "rally starts normal cooldown")
	check(not m.use_ability(0,"rally"), "cooldown prevents immediate reuse")
	m.players[0].health = 400
	check(m.use_ability(0,"repair") and m.players[0].health == 490, "repair restores90 health")
	m.abilities[0].repair = 0
	m.use_ability(0,"repair")
	check(m.players[0].health == 500, "repair cannot exceed base maximum")
	m.abilities[0].repair = 0
	check(not m.use_ability(0,"repair") and m.abilities[0].repair == 0, "full health repair not consumed")
	check(m.use_ability(0,"barrage") and m.abilities[0].barrage == 55, "barrage damages an enemy cluster")
	check(m.troop_counts(1) == 0, "barrage removes low health enemies")
	paid = m.players[0].money
	m.step(1.0)
	check(m.players[0].money >= paid+10.99, "continuous income accrues during battle")
	check(m.abilities[0].rally < 45, "ability cooldown decreases with simulation time")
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
	m.elapsed = 179.95
	m._last_deployment = 179.95
	m.step(0.1)
	check(m.phase == "overtime" and m.players[0].health == 150 and m.players[1].health == 150, "sudden death lowers both bases equally")
	paid = m.players[0].money
	m.step(1)
	check(absf(m.players[0].money-paid-16)<0.001, "overtime doubles income")
	m.players[0].health = 140
	m.overtime_remaining = 0.01
	m.step(0.05)
	check(m.phase == "ended" and m.winner == 1, "overtime health tiebreak resolves match")
	m = fresh()
	m.skip_prep()
	m.elapsed = 61
	m.step(0.1)
	check(m.phase == "ended" and m.winner == 2, "mutual inactivity produces ceasefire draw")
	m = fresh()
	m.players[0].money = 10000
	for index in range(6): m.send_troop(0,"soldier",5)
	check(m.queues[0].size() == 30 and not m.send_troop(0,"soldier"), "deployment queue bounded at30")
	# The AI buys both kinds of unit; it cannot obtain free initial defenses.
	m = Match.new(1,42)
	m.step(25.5)
	check(m.players[1].built >= 3 and m.players[1].sent >= 3, "AI prepares both towers and troops")
	check(m.players[1].spent > 0 and m.players[1].money < 500, "AI purchases consume real money")
	for index in range(2400):
		m.step(0.1)
		m.events.clear()
		if m.phase == "ended": break
	check(m.phase == "ended" and m.winner == 1, "AI attacks and defeats an undefended base")
	check(m.towers.size() <= 36 and m.troops.size() <= 120, "match entity counts remain bounded")
	_formation_tests()
	_strategy_test()
	print("DUEL RULES: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks, ", failures, " failures)")
	quit(0 if failures == 0 else 1)

func fresh() -> RefCounted:
	var m = Match.new(1,42)
	m.ai_enabled = false
	return m

func _formation_tests() -> void:
	var m = fresh()
	for index in range(3): check(m._spawn(0,"soldier"), "formation entrance accepts three columns")
	check(m.troops[0].position.z != m.troops[1].position.z and m.troops[1].position.z != m.troops[2].position.z, "troops occupy distinct formation columns")
	check(not m._spawn(0,"soldier"), "blocked entrance does not stack troop bodies")
	m.send_troop(0,"soldier")
	m.skip_prep()
	m.step(0.05)
	check(m.queues[0].size() == 1, "blocked entrance retains paid deployment in queue")
	m.step(0.5)
	check(m.queues[0].is_empty(), "paid deployment enters once front line moves")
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
	var m = Match.new(1,42)
	m.buy_research(0,"army")
	m.send_troop(0,"hulk",3)
	m.send_troop(0,"sapper",4)
	m.send_troop(0,"ranger",3)
	m.send_troop(0,"soldier",4)
	var purchase_timer := 0.0
	var order := ["hulk","sapper","ranger","soldier","soldier"]
	var next := 0
	for frame in range(2700):
		if m.phase in ["battle","overtime"]:
			purchase_timer -= 0.1
			if purchase_timer <= 0 and m.send_troop(0,order[next]):
				purchase_timer = 0.7
				next = (next+1)%order.size()
			if m.troop_counts(0) >= 6: m.use_ability(0,"rally")
			if m.troop_counts(1) >= 3: m.use_ability(0,"barrage")
			if m.players[0].health <= 410: m.use_ability(0,"repair")
		m.step(0.1)
		m.events.clear()
		if m.phase == "ended": break
	print("STRATEGY SMOKE / winner=",m.winner," hp=",m.players[0].health,"/",m.players[1].health," time=",m.elapsed)
	check(m.phase == "ended" and m.winner == 0, "normal-income combined-arms attack can defeat Regular AI")

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)
