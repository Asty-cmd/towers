extends SceneTree
const Match = preload("res://game/duel_match.gd")
const Rules = preload("res://game/duel_rules.gd")
const ProjectileStats = preload("res://scenes/projectile/projectile_stats.gd")
const BoardScene = preload("res://levels/duel_01.tscn")
const HealthComponent = preload("res://scenes/components/health_component.gd")
const HealthBarScene = preload("res://scenes/components/health_bar_3d.tscn")
## The painted level every model test plays on (injected into each Match).
var board: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	board = BoardScene.instantiate()
	root.add_child(board)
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
	check(m.troops[-1].health.max_health > Rules.TROOPS.soldier.hp, "army research affects newly deployed units")
	var x: float = m.troops[0].position.x
	m.step(0.1)
	check(m.troops[0].position.x > x, "player troops advance toward enemy base")
	check(m.send_troop(1,"runner"), "AI sends purchased troops")
	m.step(0.1)
	var enemy: Node3D = m.troops[-1]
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
	var hp: float = m.troops[0].health.health
	# Tower nodes fire projectiles; a projectile reaching a troop damages its
	# HealthComponent. (tests/combat_scene_test.gd covers the physics side.)
	m.troops[0].health.take_damage(m.tower_damage(m.towers[0]), _hit(m, m.towers[0]))
	check(m.troops[0].health.health == hp - 12.0 and m.towers[0].damage_done == 12.0, "tower projectile hits damage incoming opposing troops")
	m = fresh()
	m.buy_tower(0,"sentry",Vector2i(-2,1))
	m.skip_prep()
	m._spawn(1,"sapper")
	m.troops[0].put_on_lane(8) # beside the tower on (-2, 1)
	hp = m.towers[0].hp
	m.step(1.7)
	check(m.towers[0].hp == hp and m.troops[0].cell_index < 8, "troops never attack towers; they walk past them")
	m = fresh()
	m.skip_prep()
	m._spawn(0,"hulk")
	m.troops[0].put_on_lane(17) # next to the AI base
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
	m = Match.new(board, 0,42)
	m.step(25.5)
	check(m.players[1].built > 0 and m.players[1].sent > 0, "AI prepares both towers and troops")
	check(m.players[1].spent > 0 and m.players[1].money < 500, "AI purchases consume real money")
	for index in range(2400):
		m.step(0.1)
		m.events.clear()
		if m.phase == "ended": break
	check(m.phase == "ended" and m.winner == 1, "AI attacks and defeats an undefended base")
	check(m.towers.size() <= 36 and m.troops.size() <= 120, "match entity counts remain bounded")
	print("\n=== TROOP PURCHASING TESTS ===")
	_sending_tests()
	print("\n=== LANE TESTS ===")
	_lane_tests()
	print("\n=== STRATEGY TESTS ===")
	_strategy_test()
	print("\n=== DIFFICULTY TESTS ===")
	_difficulty_tests()
	print("\n=== WEIGHTED DECISION TESTS ===")
	_weighted_decision_tests()
	print("\n=== DECISION TIMING TESTS ===")
	_decision_timing_test()
	print("\n=== FAILED DECISION TESTS ===")
	_failed_decision_tests()
	print("\n=== REPLACEMENT TESTS ===")
	_replacement_test()
	print("\n=== SUDDEN DEATH TESTS ===")
	_sudden_death_test()
	print("\n=== BOARD TESTS ===")
	_board_tests()
	print("\n=== PROJECTILE HIT TESTS ===")
	_projectile_hit_tests()
	print("\n=== TARGETING TESTS ===")
	_targeting_tests()
	print("\n=== PROJECTILE MODIFIER TESTS ===")
	_modifier_tests()
	print("
=== HEALTH COMPONENT TESTS ===")
	_health_component_tests()

	print("\n========== DUEL RULES TEST SUMMARY ==========")
	print("Total checks: ", checks)
	print("Passed: ", checks - failures)
	print("Failed: ", failures)
	print("Overall result: ", "PASS" if failures == 0 else "FAIL")
	print("=============================================")
	quit(0 if failures == 0 else 1)

func fresh() -> RefCounted:
	var m = Match.new(board, 0,42)
	m.ai_enabled = false
	return m

func _sending_tests() -> void:
	var start_checks := checks
	var start_failure := failures
	
	for side in range(2):
		var m = fresh()
		m.skip_prep()
		for index in range(3):
			check(m.send_troop(side,"soldier"), "same-kind orders accepted immediately for side " + str(side))
		check(m.troop_counts(side) == 3, "troops enter immediately without deployment cooldown")
		check(m.players[side].money == 470, "each immediate order charges exactly one troop")
		check(m.send_troop(side,"soldier") and m.troop_counts(side) == 4, "an occupied entrance queues the troop at its base")
		check(m.players[side].money == 460 and m.players[side].sent == 4, "immediate troop charges one price and one sent count")
		m.players[side].money = 10000
		for index in range(56): m.send_troop(side,"soldier")
		var paid: float = m.players[side].money
		check(m.troop_counts(side) == 60 and not m.send_troop(side,"soldier") and m.players[side].money == paid, "both sides cap live troops without a paid queue")
	print_test_summary("TROOP SENDING", start_checks, start_failure)

## Lane cells are indexed from the player's base (0) to the AI's (18); a
## troop of side 0 walks up the indices, side 1 down.
func _lane_tests() -> void:
	var start_checks := checks
	var start_failure := failures
	var m = fresh()
	var lane = m.lane
	check(lane.size() == 19 and lane.spawn_index(0) == 1 and lane.spawn_index(1) == 17, "the lane runs base to base with spawn cells one out from each base")
	check(lane.points[1] == Vector3(-16, 0.5, 0) and lane.direction(0) == 1 and lane.direction(1) == -1, "lane cells sit on the board and each side walks its own way")
	check(not lane.is_free(0) and not lane.is_free(18) and not lane.is_free(-1) and lane.is_free(9), "base cells and cells off the lane are never free")

	# Spawning: first come, first served at the base.
	for index in range(3): check(m._spawn(0,"soldier"), "spawn accepted")
	var first: Node3D = m.troops[0]
	var second: Node3D = m.troops[1]
	var third: Node3D = m.troops[2]
	check(first.cell_index >= 0 and first.cell_index == 1 and first.visible, "the first troop takes the spawn cell")
	check(second.cell_index < 0 and third.cell_index < 0 and not second.visible, "later troops wait hidden at the base while the spawn cell is taken")
	m.step(1)
	check(first.cell_index == 1 and first.position == lane.points[1], "preparation holds every troop still")
	m.skip_prep()
	m.step(1.0)
	check(first.cell_index > 1 and second.cell_index >= 0 and third.cell_index < 0, "once the spawn cell frees, the next waiting troop enters first")
	m.step(3.0)
	var taken := {}
	var unique := true
	for troop in m.troops:
		if troop.cell_index < 0: continue
		unique = unique and not taken.has(troop.cell_index)
		taken[troop.cell_index] = true
	check(unique and third.cell_index >= 0, "one troop per lane cell, and the queue drains")

	# Moving: one cell at a time, sliding between cell centres.
	m = fresh()
	m.skip_prep()
	m._spawn(0,"soldier")
	var walker: Node3D = m.troops[0]
	walker.put_on_lane(5)
	walker.tick(0.2)
	check(walker.cell_index == 6 and m.lane.occupant(6) == walker and m.lane.occupant(5) == null, "a step claims the next cell at once and frees the last")
	check(walker.position.x > m.lane.points[5].x and walker.position.x < m.lane.points[6].x, "between cells the troop is drawn part way along the step")
	walker.tick(1.0)
	check(walker.position == m.lane.points[6] and walker.cell_index == 6, "the step ends exactly on the next cell centre")
	walker.apply_slow(0.5, 5.0)
	walker.tick(0.2)
	var slowed_x: float = walker.position.x - m.lane.points[6].x
	check(is_equal_approx(slowed_x, 2.7 * 0.5 * 0.2), "a slowed troop moves at the slowed speed")

	# Waiting behind an ally.
	m = fresh()
	m.skip_prep()
	m._spawn(0,"soldier")
	m._spawn(0,"soldier")
	var rear: Node3D = m.troops[0]
	var front: Node3D = m.troops[1]
	rear.put_on_lane(5)
	front.put_on_lane(6)
	rear.tick(1.0)
	check(rear.cell_index == 5 and rear.position == m.lane.points[5], "an ally in the next cell makes a troop wait")

	# Attacking what is in front.
	m = fresh()
	m.skip_prep()
	m._spawn(0,"soldier")
	m._spawn(1,"hulk")
	var soldier: Node3D = m.troops[0]
	var hulk: Node3D = m.troops[1]
	soldier.put_on_lane(5)
	hulk.put_on_lane(6)
	soldier.tick(0.2)
	check(hulk.health.health == hulk.health.max_health - soldier.damage and soldier.cell_index == 5, "a troop stops and hits the enemy in the next cell")
	soldier.tick(0.2)
	check(hulk.health.health == hulk.health.max_health - soldier.damage, "it waits out its attack interval between blows")
	hulk.put_on_lane(7)
	var hp: float = hulk.health.health
	soldier.tick(1.0)
	check(hulk.health.health == hp, "a melee troop cannot hit an enemy two cells away")

	# Ranged troops fire past their own front line.
	m = fresh()
	m.skip_prep()
	m._spawn(0,"ranger")
	m._spawn(0,"hulk")
	m._spawn(1,"hulk")
	var ranger: Node3D = m.troops[0]
	var guard: Node3D = m.troops[1]
	var enemy: Node3D = m.troops[2]
	check(ranger.reach == 2 and guard.reach == 1, "reach is the troop's range in whole cells, at least one")
	ranger.put_on_lane(4)
	guard.put_on_lane(5)
	enemy.put_on_lane(6)
	ranger.tick(0.2)
	check(enemy.health.health < enemy.health.max_health and guard.health.ratio() == 1.0, "a ranged troop fires past its ally at the enemy behind")

	# Deaths free the cell and pay the killer.
	var money: float = m.players[0].money
	enemy.health.take_damage(9999.0, {"side": 0})
	check(m.lane.occupant(6) == null and not m.troops.has(enemy) and m.players[0].money == money + Rules.TROOPS.hulk.bounty, "a dead troop leaves its cell and pays its bounty")

	# The enemy base.
	m = fresh()
	m.skip_prep()
	m._spawn(0,"soldier")
	var attacker: Node3D = m.troops[0]
	attacker.put_on_lane(17)
	attacker.tick(0.2)
	check(m.players[1].health == 500 - Rules.TROOPS.soldier.damage and attacker.cell_index == 17, "next to the enemy base a troop stops and attacks it")
	m = fresh()
	m.skip_prep()
	m._spawn(0,"ranger")
	m.troops[0].put_on_lane(16)
	m.troops[0].tick(0.2)
	check(m.players[1].health < 500 and m.troops[0].cell_index == 16, "a ranged troop hits the base from two cells away")

	# Bases shoot enemy troops that come within three cells.
	m = fresh()
	m.skip_prep()
	m._spawn(1,"hulk")
	m._spawn(1,"hulk")
	var near: Node3D = m.troops[0]
	var far: Node3D = m.troops[1]
	near.put_on_lane(3)
	far.put_on_lane(9)
	m._update_bases(0.1)
	check(near.health.ratio() < 1.0 and far.health.ratio() == 1.0, "a base shoots the enemy troop within its reach only")
	print_test_summary("LANE", start_checks, start_failure)


func _strategy_test() -> void:
	var start_checks := checks
	var start_failure := failures
	
	var m = Match.new(board, 0,42)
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
	print_test_summary("STRATEGY", start_checks, start_failure)


func _difficulty_tests() -> void:
	var start_checks := checks
	var start_failure := failures
	
	check(Rules.DIFFICULTIES.size() == 5, "five opponent difficulties")
	for mode in range(5):
		var m = Match.new(board, mode,42)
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
	print_test_summary("DIFFICULTY", start_checks, start_failure)


# Find a repeatable first decision without hard-coding Godot's seed-to-roll mapping.
func _decision_seed(roll: int, index: int = 0, choices: int = 1) -> int:
	var random := RandomNumberGenerator.new()
	for seed_value in range(100000):
		random.seed = seed_value
		if random.randi_range(0, 99) == roll and random.randi_range(0, choices - 1) == index:
			return seed_value
	assert(false, "Could not find a seed for the requested decision")
	return -1

func _ai_match(seed_value: int, own_count: int, mode: int = 0) -> RefCounted:
	var m = Match.new(board, mode, seed_value)
	m.players[1].money = 9999
	m.buy_tower(0, "sentry", Vector2i(-1, 1))
	for index in range(own_count):
		m.buy_tower(1, "sentry", Vector2i(1 + index % 7, 1 + floori(index / 7.0)))
	m.events.clear()
	return m

func _weighted_decision_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	
	var expected := RandomNumberGenerator.new()
	for roll in range(100):
		var seed_value := _decision_seed(roll)
		for count in [4, 5]:
			for mode in range(Rules.DIFFICULTIES.size()):
				var m = _ai_match(seed_value, count, mode)
				var scenario: int = (roll + mode) % 3
				if scenario > 0:
					m.skip_prep()
					m.events.clear()
				if scenario == 2:
					m.elapsed = Rules.SUDDEN_DEATH_TIME
				expected.seed = seed_value
				expected.randi_range(0, 99)
				m.ai.step(m, 1.0)
				var valid := false
				var expected_events := 1
				if roll < 20:
					var kind: String = Rules.RESEARCH.keys()[expected.randi_range(0, Rules.RESEARCH.size() - 1)]
					valid = m.research[1][kind] == 1
				elif roll < (40 if count < 5 else 30):
					if scenario == 2:
						expected_events = 0
						valid = m.players[1].built == count
					else:
						var kind: String = Rules.TOWERS.keys()[expected.randi_range(0, Rules.TOWERS.size() - 1)]
						valid = m.players[1].built == count + 1 and m.towers.back().kind == kind
				elif roll < 50:
					var index := expected.randi_range(0, count - 1)
					valid = m.towers[index + 1].level == 2
				elif roll < 80:
					var kind: String = Rules.TROOPS.keys()[expected.randi_range(0, Rules.TROOPS.size() - 1)]
					valid = m.troops.size() == 1 and m.troops[0].kind == kind
				else:
					expected_events = 0
					valid = m.events.is_empty()
				check(valid and m.events.size() == expected_events,
					"roll %d at rank %d with %d towers makes the expected single decision" % [roll, mode, count])
	print_test_summary("WEIGHTED AI", start_checks, start_failures)

func _decision_timing_test() -> void:
	var start_checks := checks
	var start_failures := failures
	
	var m = _ai_match(_decision_seed(50), 0)
	var initial: int = m.ai.rng.state
	m.step(0.75)
	check(m.ai.rng.state == initial, "AI waits a full game second before its first roll")
	m.skip_prep()
	m.step(0.25)
	check(m.players[1].sent == 1, "the first decision carries fractional time across preparation and battle")
	var first: int = m.ai.rng.state
	m.step(0.99)
	check(m.ai.rng.state == first, "the AI cannot roll early on its second decision")
	m.step(0.01)
	check(m.ai.rng.state != first, "the AI rolls again exactly one game second later")

	# The decision can spend income earned during its first full second in battle.
	var seed_value := _decision_seed(50, Rules.TROOPS.keys().find("hulk"), Rules.TROOPS.size())
	m = _ai_match(seed_value, 0)
	m.players[1].money = Rules.TROOPS.hulk.cost - m.players[1].income
	m.skip_prep()
	m.step(1.0)
	check(m.players[1].sent == 1 and is_zero_approx(m.players[1].money),
		"the first battle second can fund the exact price of the selected troop")
	print_test_summary("DECISION TIMING", start_checks, start_failures)


func _check_ai_waits(m: RefCounted, description: String) -> void:
	m.events.clear()
	var cash: float = m.players[1].money
	m.ai.step(m, 1.0)
	check(m.events.is_empty() and m.players[1].money == cash, description)

func _failed_decision_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	
	var seed_value := _decision_seed(50, Rules.TROOPS.keys().find("hulk"), Rules.TROOPS.size())
	var m = _ai_match(seed_value, 2)
	m.players[1].money = Rules.TROOPS.soldier.cost
	_check_ai_waits(m, "an unaffordable Guardian consumes the roll even when a soldier is affordable")
	seed_value = _decision_seed(0, Rules.RESEARCH.keys().find("economy"), Rules.RESEARCH.size())
	m = _ai_match(seed_value, 1)
	m.players[1].money = Rules.research_cost("army", 0)
	_check_ai_waits(m, "an unaffordable research path cannot fall back to a cheaper one")
	m = _ai_match(seed_value, 1)
	m.research[1].economy = 3
	_check_ai_waits(m, "a selected maximum-level research path consumes the roll")
	m = _ai_match(_decision_seed(40), 0)
	_check_ai_waits(m, "an upgrade roll without owned towers consumes the second")
	seed_value = _decision_seed(40, 1, 2)
	m = _ai_match(seed_value, 2)
	m.upgrade_tower(1, m.towers[2].id)
	m.players[1].money = Rules.upgrade_cost("sentry", 1)
	_check_ai_waits(m, "an unaffordable upgrade cannot fall back to a cheaper tower")
	m.players[1].money = 9999
	m.upgrade_tower(1, m.towers[2].id)
	m.ai.rng.seed = seed_value
	_check_ai_waits(m, "a selected maximum-level tower consumes the roll")
	print_test_summary("FAILED DECISION", start_checks, start_failures)

func _replacement_test() -> void:
	var start_checks := checks
	var start_failures := failures
	
	var seed_value := _decision_seed(20, Rules.TOWERS.keys().find("sniper"), Rules.TOWERS.size())
	var m = _ai_match(seed_value, Rules.TOWER_LIMIT)
	var weakest: Dictionary = m.towers.back()
	m.upgrade_tower(1, weakest.id)
	m.upgrade_tower(1, weakest.id)
	weakest.hp = 30.0
	m.towers[1].hp = 20.0 # Fewer remaining hit points, but a higher fraction.
	m.towers[0].hp = 1.0 # The player's tower is never a candidate.
	var cost: int = Rules.TOWERS.sniper.cost
	m.players[1].money = cost - 1
	_check_ai_waits(m, "an unaffordable tower at capacity cannot trigger a sale")
	m.players[1].money = cost
	m.ai.rng.seed = seed_value
	m.ai.step(m, 1.0)
	check(m.events.size() == 2 and m.events[0].type == "sell" and m.events[1].type == "build",
		"an affordable purchase at capacity sells first, then builds one tower")
	check(m.get_tower(weakest.id).is_empty() and m.towers.size() == Rules.TOWER_LIMIT + 1 and m.towers.back().kind == "sniper",
		"replacement removes the owned tower with the lowest remaining health fraction")
	check(m.players[1].money == floor(weakest.invested * 0.7), "replacement credits the usual sale refund and pays the full purchase price")
	print_test_summary("REPLACEMENT", start_checks, start_failures)

func _sudden_death_test() -> void:
	var start_checks := checks
	var start_failures := failures
	
	var m = fresh()
	m.step(24.0)
	m.skip_prep()
	m.step(599.95)
	check(not m.is_sudden_death(), "preparation time does not count toward the ten-minute cutoff")
	for side in range(2):
		var x := -1 if side == 0 else 1
		check(m.buy_tower(side, "sentry", Vector2i(x, 1)), "both sides can still build just before 10:00")
	m.step(0.05)
	check(m.is_sudden_death() and m.winner == -1, "sudden death begins at exactly ten battle minutes")
	for side in range(2):
		var x := -1 if side == 0 else 1
		var cell := Vector2i(x, 2)
		var cash: float = m.players[side].money
		check(not m.can_build(side, cell) and not m.buy_tower(side, "sentry", cell), "sudden death blocks new towers for either side")
		check(m.players[side].money == cash and m.players[side].built == 1, "rejected construction costs no cash and creates no tower")
		check(m.upgrade_tower(side, m.towers[side].id) and m.towers[side].level == 2, "existing towers can still upgrade")
		check(m.buy_research(side, "army") and m.send_troop(side, "soldier"), "research and troop purchases continue")

	# Schedule a funded, at-capacity build on the very tick that starts sudden death.
	m = _ai_match(_decision_seed(20), Rules.TOWER_LIMIT)
	m.skip_prep()
	m.elapsed = 599.0
	m.events.clear()
	var tower_id: int = m.towers[1].id
	m.towers[1].hp = 1.0
	var spent: float = m.players[1].spent
	m.step(1.0)
	check(m.is_sudden_death() and m.players[1].spent == spent and m.players[1].built == Rules.TOWER_LIMIT,
		"the AI spends nothing on a build rolled at the ten-minute cutoff")
	check(not m.get_tower(tower_id).is_empty() and m.towers.size() == Rules.TOWER_LIMIT + 1,
		"the AI keeps its weakest tower when a replacement build becomes an idle turn")
	print_test_summary("SUDDEN DEATH", start_checks, start_failures)

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func print_test_summary(test_name: String, start_checks: int, start_failures: int) -> void:
	var total := checks - start_checks
	var failed := failures - start_failures
	print("%s: %d/%d passed | %d failed" % [test_name, total - failed, total, failed])

# --- Board (level/board.gd) -------------------------------------------------
# Black-box: equivalence classes of cells (own pad / enemy pad / lane / ground /
# off the map) and the boundaries between them, plus a regression check that
# the painted level allows exactly the cells the old hard-coded rule did.

func _old_build_owner(cell: Vector2i) -> int:
	if absi(cell.x) > 7 or absi(cell.y) > 3 or cell.y == 0 or cell.x == 0: return -1
	return 0 if cell.x < 0 else 1

func _board_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	var cases := {
		Vector2i(-3, 1): 0, Vector2i(3, -2): 1, # own / enemy pad
		Vector2i(-3, 0): -1, Vector2i(0, 2): -1, # lane / centre ground
		Vector2i(-9, 2): -1, Vector2i(-20, 0): -1, # border ground / off the map
		Vector2i(-1, 1): 0, Vector2i(0, 1): -1, Vector2i(1, 1): 1, # centre boundary
		Vector2i(-7, 3): 0, Vector2i(-8, 3): -1, Vector2i(-7, 4): -1, # outer boundaries
		Vector2i(-7, -3): 0, Vector2i(-7, -4): -1, Vector2i(-2, 1): 0, Vector2i(-2, -1): 0,
	}
	for cell in cases:
		check(board.pad_owner(cell) == cases[cell], "pad owner of %s is %d" % [cell, cases[cell]])
	var same := true
	for x in range(-11, 12):
		for y in range(-6, 7):
			same = same and board.pad_owner(Vector2i(x, y)) == _old_build_owner(Vector2i(x, y))
	check(same, "painted pads match the old hard-coded build rule cell for cell")
	var pads: Array[Vector2i] = board.pad_cells(1)
	check(board.pad_cells(0).size() == 42 and pads.size() == 42, "each side has 42 pads")
	var sorted := true
	for i in range(1, pads.size()):
		sorted = sorted and (pads[i - 1].x < pads[i].x or (pads[i - 1].x == pads[i].x and pads[i - 1].y < pads[i].y))
	check(sorted and pads[0] == Vector2i(1, -3), "AI pads come sorted by x then z")
	var round_trip := true
	for cell in board.pad_cells(0) + pads + board.lane(0):
		round_trip = round_trip and board.world_to_cell(board.cell_to_world(cell)) == cell
	check(round_trip, "cell -> world -> cell round-trips for every used cell")
	check(board.cell_to_world(Vector2i(-3, 1)) == Vector3(-6, 0, 2), "cells keep the original 2-unit spacing")
	check(board.world_to_cell(Vector3(-1.0, 0, 0)) == Vector2i(0, 0) and board.world_to_cell(Vector3(-1.001, 0, 0)) == Vector2i(-1, 0), "cell borders sit halfway between centres")
	check(board.world_to_cell(Vector3(0.999, 5, 0.999)) == Vector2i(0, 0) and board.world_to_cell(Vector3(1.0, 0, 1.0)) == Vector2i(1, 1), "height is ignored and the upper border belongs to the next cell")
	var lane: Array[Vector2i] = board.lane(0)
	check(lane.front() == board.base_cells[0] and lane.back() == board.base_cells[1], "lane runs from own base to enemy base")
	var connected := true
	for i in range(1, lane.size()):
		var step := lane[i] - lane[i - 1]
		connected = connected and absi(step.x) + absi(step.y) == 1
		if i < lane.size() - 1: connected = connected and board.is_lane(lane[i])
	check(connected, "lane is a connected path of lane tiles")
	var reversed := lane.duplicate()
	reversed.reverse()
	check(board.lane(1) == reversed, "the AI walks the same lane in reverse")
	check(board.base_position(0) == Vector3(-18, 0, 0) and board.base_position(1) == Vector3(18, 0, 0), "bases stand where the scene's bases are")
	print_test_summary("BOARD", start_checks, start_failures)

# --- Troop health (the HealthComponent owns it; the match listens) ----------
# Damage goes straight to a troop's HealthComponent; the match only reacts to
# its signals: crediting the tower that fired, removing the dead troop and
# paying the bounty to the killer's side.

## A ProjectileStats as `tower` would fire it; `extra` overrides fields by name.
func _hit(m: RefCounted, tower: Dictionary, extra: Dictionary = {}) -> Resource:
	var shot := ProjectileStats.new()
	shot.tower_id = tower.id
	shot.side = tower.side
	shot.damage = m.tower_damage(tower)
	for field in extra: shot.set(field, extra[field])
	return shot

func _projectile_hit_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	var m = fresh()
	m.buy_tower(0, "sentry", Vector2i(-2, 1))
	var tower: Dictionary = m.towers[0]
	m.skip_prep()
	m._spawn(1, "hulk")
	var target: Node3D = m.troops[0]
	check(target.health.health == Rules.TROOPS.hulk.hp and target.health.max_health == Rules.TROOPS.hulk.hp, "a new troop's HP lives in its own HealthComponent")
	var hp: float = target.health.health
	target.health.take_damage(12.0, _hit(m, tower))
	check(target.health.health == hp - 12.0 and tower.damage_done == 12.0, "a projectile's damage lowers the troop's health and credits its tower")
	target.health.take_damage(5.0, {"side": 0})
	check(tower.damage_done == 12.0, "damage from a source without a tower credits no tower")
	target.apply_slow(0.45, 2.0)
	check(target.slow_time == 2.0 and is_equal_approx(target.slow_factor, 0.55), "a frost hit slows the troop")
	m.events.clear()
	m.report_explosion(tower.position, target.position, 0)
	check(m.events.size() == 1 and m.events[0].type == "explosion", "splash hits announce an explosion effect")
	m._spawn(1, "soldier")
	var victim: Node3D = m.troops[1]
	var kills: int = m.players[0].kills
	var money: float = m.players[0].money
	victim.health.take_damage(999.0, _hit(m, tower))
	check((m.get_troop(victim.id) == null) and victim.health.health == 0.0, "a lethal hit removes the troop")
	check(tower.kills == 1 and m.players[0].kills == kills + 1 and m.players[0].money == money + Rules.TROOPS.soldier.bounty, "lethal hits credit the tower kill and the bounty")
	check(is_equal_approx(tower.damage_done, 12.0 + Rules.TROOPS.soldier.hp), "a tower is credited only the health a troop actually had")
	victim.health.take_damage(999.0, _hit(m, tower))
	check(tower.kills == 1 and m.players[0].kills == kills + 1, "a dead troop cannot be killed twice")
	hp = target.health.health
	var shot := _hit(m, tower)
	m.sell_tower(0, tower.id)
	kills = m.players[0].kills
	target.health.take_damage(hp, shot)
	check((m.get_troop(target.id) == null) and m.players[0].kills == kills + 1, "a projectile still kills after its tower is sold, and the side gets the kill")
	m = fresh()
	m.skip_prep()
	m._spawn(0, "soldier")
	m._spawn(1, "soldier")
	var ally: Node3D = m.troops[0]
	money = m.players[1].money
	ally.health.take_damage(999.0, {"side": 1})
	check(m.players[1].money == money + Rules.TROOPS.soldier.bounty and m.players[1].kills == 1, "melee and base kills pay the attacking side")
	print_test_summary("PROJECTILE HITS", start_checks, start_failures)

# --- DuelMatch.target_score (which enemy a tower shoots) ----------------------

func _targeting_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	var m = fresh()
	m.buy_tower(0, "sentry", Vector2i(-2, 1))
	var tower: Dictionary = m.towers[0]
	m._spawn(1, "hulk")
	m._spawn(1, "runner")
	var hulk: Node3D = m.troops[0]
	var runner: Node3D = m.troops[1]
	hulk.put_on_lane(9)   # x = 0, beside the tower
	runner.put_on_lane(3) # x = -12, deep in the player's half
	check(m.target_score(tower, runner) > m.target_score(tower, hulk), "First prefers the enemy furthest along its lane")
	m.cycle_target(0, tower.id)
	check(tower.target == "Strongest" and m.target_score(tower, hulk) > m.target_score(tower, runner), "Strongest prefers the enemy with most HP")
	m.cycle_target(0, tower.id)
	check(tower.target == "Nearest" and m.target_score(tower, hulk) > m.target_score(tower, runner), "Nearest prefers the closest enemy")
	print_test_summary("TARGETING", start_checks, start_failures)

# --- Projectile modifiers (command pattern) ----------------------------------

func _modifier_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	var Factory = load("res://scenes/projectile/modifier_factory.gd")
	check(Factory.for_tower(Rules.TOWERS.sentry).is_empty() and Factory.for_tower(Rules.TOWERS.sniper).is_empty(), "plain towers carry no modifiers")
	check(Factory.for_tower(Rules.TOWERS.cannon).size() == 1 and Factory.for_tower(Rules.TOWERS.frost).size() == 1, "cannon and frost each carry one modifier")
	var shot := ProjectileStats.new()
	for modifier in Factory.for_tower(Rules.TOWERS.cannon): modifier.apply(shot)
	check(shot.splash_radius == Rules.TOWERS.cannon.splash and shot.slow == 0.0, "the splash modifier sets the splash radius only")
	shot = ProjectileStats.new()
	for modifier in Factory.for_tower(Rules.TOWERS.frost): modifier.apply(shot)
	check(shot.slow == Rules.TOWERS.frost.slow and shot.slow_time == 2.0 and shot.splash_radius == 0.0, "the slow modifier sets the slow amount and duration only")
	# Each projectile carries its own stats (Local To Scene), so modifying one
	# shot never changes another, nor the scene file's defaults.
	var ProjectileScene = load("res://scenes/projectile/projectile.tscn")
	var first = ProjectileScene.instantiate()
	var second = ProjectileScene.instantiate()
	for modifier in Factory.for_tower(Rules.TOWERS.cannon): modifier.apply(first.stats)
	check(first.stats != second.stats and second.stats.splash_radius == 0.0, "each projectile instance has its own stats copy")
	first.free()
	second.free()
	print_test_summary("PROJECTILE MODIFIERS", start_checks, start_failures)

# --- HealthComponent and HealthBar3D (composition + observer) ----------------
# Which signals each change emits, clamping, the one-time died signal, and
# the bar following the component it listens to.

func _health_component_tests() -> void:
	var start_checks := checks
	var start_failures := failures
	var health := HealthComponent.new()
	var log := []
	health.health_changed.connect(func(value: float, maximum: float) -> void: log.append(["changed", value, maximum]))
	health.damaged.connect(func(amount: float, source: Variant) -> void: log.append(["damaged", amount, source]))
	health.healed.connect(func(amount: float) -> void: log.append(["healed", amount]))
	health.died.connect(func(source: Variant) -> void: log.append(["died", source]))

	health.reset(150.0, 150.0)
	check(log == [["changed", 150.0, 150.0]] and health.ratio() == 1.0, "reset announces the new health without damage or healing")
	log.clear()
	health.set_health(150.0, 150.0)
	check(log.is_empty(), "setting the same values emits nothing")
	health.take_damage(30.0, "arrow")
	check(log == [["changed", 120.0, 150.0], ["damaged", 30.0, "arrow"]] and is_equal_approx(health.ratio(), 0.8), "damage lowers health and reports the amount and its source")
	log.clear()
	health.heal(500.0)
	check(log == [["changed", 150.0, 150.0], ["healed", 30.0]], "healing is clamped to max health")
	log.clear()
	health.take_damage(0.0)
	health.heal(-5.0)
	check(log.is_empty(), "zero or negative amounts change nothing")
	health.take_damage(500.0, "cannon")
	check(health.health == 0.0 and health.is_dead() and log.back() == ["died", "cannon"] and log[-2] == ["damaged", 150.0, "cannon"], "health stops at zero and the component dies, naming the killer")
	log.clear()
	health.take_damage(10.0)
	check(log.is_empty(), "a dead component takes no more damage")
	health.heal(20.0)
	check(not health.is_dead() and log.back() == ["healed", 20.0], "healing above zero revives the component")
	log.clear()
	health.set_health(20.0, 40.0)
	check(log == [["changed", 20.0, 40.0]] and health.ratio() == 0.5, "a new maximum alone is neither damage nor healing")

	var bar = HealthBarScene.instantiate()
	bar.health = health
	bar.low_threshold = 0.35
	root.add_child(health)
	root.add_child(bar)
	health.set_health(40.0, 40.0)
	check(not bar.visible, "the bar hides at full health")
	health.take_damage(10.0)
	check(bar.visible and is_equal_approx(bar.shown_ratio(), 0.75) and is_equal_approx(bar._fill_mesh.size.x, bar.size.x * 0.75), "the bar follows the component it listens to")
	check(bar._fill.material_override.albedo_color == bar.fill_color, "the fill keeps its colour above the low threshold")
	health.take_damage(20.0)
	check(bar._fill.material_override.albedo_color == bar.low_color, "the fill turns to the low colour at the threshold")
	health.heal(100.0)
	bar.always_show = true
	check(bar.visible, "always_show keeps the bar visible at full health")
	bar.free()
	health.free()
	print_test_summary("HEALTH COMPONENT", start_checks, start_failures)
