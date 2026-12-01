extends SceneTree
## Small unit tests: each group tests one unit in isolation, and its cases come
## from one test-design technique (CS180 Lec 9-12):
##   Black box (cases from the documented behaviour): equivalence partitions and
##   boundary values, a decision table, state transitions.
##   White box (cases from the code's control flow): path and edge coverage.
##   Test double: a stub troop stands in for the real one.
## Every unit is deterministic (no timers, no randomness), so runs repeat.
##   godot --headless --path . --script res://tests/unit_test.gd

const Rules = preload("res://game/duel_rules.gd")
const Health = preload("res://scenes/components/health_component.gd")
const Factory = preload("res://scenes/projectile/modifier_factory.gd")
const SplashModifier = preload("res://scenes/projectile/modifiers/splash_modifier.gd")
const SlowModifier = preload("res://scenes/projectile/modifiers/slow_modifier.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


## Assert-equal: a failure shows what was expected and what came back.
func expect(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual == expected:
		print("  PASS: %s" % message)
	else:
		failures += 1
		print("  FAIL: %s | expected: %s | actual: %s" % [message, expected, actual])


func run_checks() -> void:
	_upgrade_cost_boundaries()
	_elo_partitions()
	_take_damage_decision_table()
	_health_state_transitions()
	_modifier_factory_paths()
	_elo_rounding_edges()
	_slow_modifier_with_stub()
	print("UNIT TEST TOTAL: %d/%d passed | %d failed" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


# --- Black box: equivalence partitions + boundary values ----------------------

## Spec: upgrading from level 1 costs 80% of the tower's price, from level 2
## 130%; level 3 is the maximum, so it (and anything above) costs 0, as does an
## unknown tower. Partitions {1}, {2}, {>=3}, unknown kind; both sides of the
## 1|2 and 2|3 boundaries are tested. Sentry costs 50.
func _upgrade_cost_boundaries() -> void:
	expect(Rules.upgrade_cost("sentry", 1), 40, "upgrade from level 1 costs 80%")
	expect(Rules.upgrade_cost("sentry", 2), 65, "upgrade from level 2 costs 130%")
	expect(Rules.upgrade_cost("sentry", 3), 0, "a max-level tower cannot be upgraded")
	expect(Rules.upgrade_cost("sentry", 4), 0, "levels above the max cannot be upgraded")
	expect(Rules.upgrade_cost("castle", 1), 0, "an unknown tower has no upgrade")


## Spec: a win raises ELO, a loss lowers it, a draw against an equal opponent
## keeps it; ELO never drops below 100 and a rating below 100 counts as 100.
## Score partitions: win (1), draw (0.5), loss (0), out of range (> 1).
## ELO boundary at the 100 floor: below (50), on (100), just above (101), clear (120).
func _elo_partitions() -> void:
	expect(Rules.elo_after_result(200, 0, 1.0), 216, "equal-rated win gains 16")
	expect(Rules.elo_after_result(200, 0, 0.5), 200, "equal-rated draw keeps the rating")
	expect(Rules.elo_after_result(200, 0, 0.0), 184, "equal-rated loss loses 16")
	expect(Rules.elo_after_result(200, 0, 2.0), 216, "a score above 1 counts as a win")
	expect(Rules.elo_after_result(120, 0, 0.0), 108, "a loss well above the floor is not clamped")
	expect(Rules.elo_after_result(101, 0, 0.0), 100, "a loss just above the floor stops at 100")
	expect(Rules.elo_after_result(100, 0, 0.0), 100, "a loss at the floor stays at 100")
	expect(Rules.elo_after_result(50, 0, 1.0), Rules.elo_after_result(100, 0, 1.0), "a rating below 100 counts as 100")


# --- Black box: decision table -------------------------------------------------

## HealthComponent at `value` / 100 whose signals are counted in `events`.
func _health(value: float, events: Dictionary) -> Node:
	var health = Health.new()
	health.reset(value, 100.0)
	events.merge({"damaged": 0, "died": 0, "healed": 0})
	health.damaged.connect(func(_amount, _source): events["damaged"] += 1)
	health.died.connect(func(_source): events["died"] += 1)
	health.healed.connect(func(_amount): events["healed"] += 1)
	return health


## take_damage(amount):     | R1 | R2 | R3   | R4
##   amount > 0             | N  | Y  | Y    | Y
##   already dead           | -  | Y  | N    | N
##   amount >= health       | -  | -  | N    | Y
##   -> health              | =  | =  | down | 0
##   -> damaged / died      | -  | -  | 1/0  | 1/1
## ("-" = does not matter, so those columns were merged.)
func _take_damage_decision_table() -> void:
	var events := {}
	var health = _health(50.0, events)
	health.take_damage(0.0)
	expect([health.health, events.damaged, events.died], [50.0, 0, 0], "R1: no damage changes nothing")
	health.free()

	events = {}
	health = _health(0.0, events)
	health.take_damage(10.0)
	expect([health.health, events.damaged, events.died], [0.0, 0, 0], "R2: a dead component ignores damage")
	health.free()

	events = {}
	health = _health(50.0, events)
	health.take_damage(20.0)
	expect([health.health, events.damaged, events.died], [30.0, 1, 0], "R3: non-lethal damage lowers health only")
	health.free()

	events = {}
	health = _health(50.0, events)
	health.take_damage(80.0)
	expect([health.health, events.damaged, events.died], [0.0, 1, 1], "R4: lethal damage stops at 0 and dies")
	health.free()


# --- Black box: state transitions ----------------------------------------------

## States: Alive, Dead. Every transition, valid and invalid:
##   Alive --non-lethal damage--> Alive
##   Alive --lethal damage------> Dead   (died emitted)
##   Dead  --damage-------------> Dead   (ignored: no second death)
##   Dead  --heal---------------> Alive
##   Alive --lethal damage------> Dead   (died emitted again)
func _health_state_transitions() -> void:
	var events := {}
	var health = _health(100.0, events)
	health.take_damage(40.0)
	expect([health.is_dead(), events.died], [false, 0], "Alive -> Alive on non-lethal damage")
	health.take_damage(60.0)
	expect([health.is_dead(), events.died], [true, 1], "Alive -> Dead on lethal damage")
	health.take_damage(10.0)
	expect([health.is_dead(), events.died], [true, 1], "Dead -> Dead: damage is ignored, no second death")
	health.heal(25.0)
	expect([health.is_dead(), health.health, events.healed], [false, 25.0, 1], "Dead -> Alive on heal")
	health.take_damage(25.0)
	expect([health.is_dead(), events.died], [true, 2], "a healed component can die again")
	health.free()


# --- White box: path coverage --------------------------------------------------

## for_tower() runs two independent ifs (splash > 0, slow > 0), so its control
## flow has 4 paths. TT alone covers every statement; TT + FF cover every edge;
## all 4 cover every path. FF uses missing keys and TF an explicit 0.0, so both
## ways a condition can be false are exercised.
func _modifier_factory_paths() -> void:
	expect(_scripts(Factory.for_tower({"splash": 2.0, "slow": 0.45})), [SplashModifier, SlowModifier], "path TT: splash and slow")
	expect(_scripts(Factory.for_tower({})), [], "path FF: no modifiers")
	expect(_scripts(Factory.for_tower(Rules.TOWERS.cannon)), [SplashModifier], "path TF: cannon splashes only")
	expect(_scripts(Factory.for_tower(Rules.TOWERS.frost)), [SlowModifier], "path FT: frost slows only")
	expect(Factory.for_tower(Rules.TOWERS.cannon)[0].radius, Rules.TOWERS.cannon.splash, "the splash modifier gets the tower's radius")


func _scripts(modifiers: Array) -> Array:
	return modifiers.map(func(modifier): return modifier.get_script())


# --- White box: edge coverage --------------------------------------------------

## elo_after_result() branches on the score (win / loss / other) and, for a win
## or loss, forces a change of at least 1 point when rounding gives 0. Each
## case takes a different edge: the win guard firing, the loss guard firing,
## and the draw branch with no guard. (Wins and losses where the guard does not
## fire are covered by the partitions above.)
func _elo_rounding_edges() -> void:
	expect(Rules.elo_after_result(100000, 0, 1.0), 100001, "win guard: a rounded-to-0 win still gains 1")
	expect(Rules.elo_after_result(250, 4, 0.0), 249, "loss guard: a rounded-to-0 loss still loses 1")
	expect(Rules.elo_after_result(1000, 4, 0.5), 1000, "draw branch: no guard, equal draw keeps the rating")


# --- Test double: stub ---------------------------------------------------------

## Stands in for a troop: records the slow it is given, so the modifier can be
## tested without a lane, a match or a scene.
class StubTroop extends Node3D:
	var slowed := []

	func apply_slow(amount: float, seconds: float) -> void:
		slowed = [amount, seconds]


func _slow_modifier_with_stub() -> void:
	var troop := StubTroop.new()
	SlowModifier.new(0.3, 1.5).on_hit(null, troop)
	expect(troop.slowed, [0.3, 1.5], "the slow modifier slows the troop it hits by its amount and duration")
	troop.free()
