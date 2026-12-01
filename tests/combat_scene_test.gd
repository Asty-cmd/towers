extends SceneTree
## Integration test for self-driven towers (run headless, real physics):
##   godot --headless --path . --script res://tests/combat_scene_test.gd
## Builds a minimal world (board + match + actor scenes, no HUD) and lets the
## physics engine run, checking that towers sense enemies with their Range
## sphere, fire homing projectiles, and that a projectile colliding with a
## troop hitbox deals the tower's damage through the match.

const Match = preload("res://game/duel_match.gd")
const BoardScene = preload("res://levels/duel_01.tscn")
const TowerScene = preload("res://scenes/tower/tower.tscn")
const TroopScene = preload("res://scenes/troop/troop.tscn")

var checks := 0
var failures := 0
var board: Node
var world: Node3D
var shots: Node3D
var m: RefCounted
var troop_nodes := {}


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("  PASS: %s" % message)
	else:
		failures += 1
		print("  FAIL: %s" % message)


func run_checks() -> void:
	board = BoardScene.instantiate()
	root.add_child(board)

	# 1. A sentry shoots an enemy inside its range; one projectile, one hit.
	_fresh_world()
	var sentry := _place(0, "sentry", Vector2i(-2, 1))
	var hulk := _spawn(1, "hulk", Vector3(-2, 0.5, 0))
	var hp: float = hulk.health.health
	var saw_projectile := await _run_until(func() -> bool: return shots.get_child_count() > 0, 60)
	check(saw_projectile, "a tower fires a projectile at an enemy inside its Range sphere")
	check(hulk.health.health == hp, "damage waits for the projectile to arrive")
	var landed := await _run_until(func() -> bool: return hulk.health.health < hp, 60)
	check(landed and is_equal_approx(hulk.health.health, hp - 12.0), "the projectile collides with the troop and damages its HealthComponent")
	check(is_equal_approx(m.get_tower(sentry.tower_id).damage_done, 12.0), "the match credits the tower that fired")
	await _frames(1)
	var hulk_node: Node3D = troop_nodes[hulk.id]
	check(hulk_node.health == hulk.health and hulk_node.health.get_parent() == hulk_node, "the troop node carries its HealthComponent as a child")
	check(hulk_node.health_bar.visible, "the troop's health bar shows once it is hurt")
	check(hulk_node.health_bar._back.mesh.size == Vector2(0.95, 0.1) and sentry.health_bar._back.mesh.size == Vector2(1.35, 0.12), "each scene's health bar uses the size set in the scene")
	check(not sentry.health_bar.visible, "an unhurt tower hides its health bar")
	sentry.set_selected(true)
	check(sentry.health_bar.visible, "a selected tower shows its health bar")
	await _frames(2)
	check(shots.get_child_count() <= 1, "a projectile is used up by its hit")

	# 2. Friendly troops and enemies out of range are ignored.
	_fresh_world()
	_place(0, "sentry", Vector2i(-2, 1))
	var friend := _spawn(0, "soldier", Vector3(-2, 0.5, 0))
	var distant := _spawn(1, "soldier", Vector3(12, 0.5, 0))
	var fired := await _run_until(func() -> bool: return shots.get_child_count() > 0, 45)
	check(not fired and friend.health.ratio() == 1.0 and distant.health.ratio() == 1.0, "towers ignore friendly troops and enemies outside their range")

	# 3. Pausing (time scale 0) freezes towers and projectiles.
	_fresh_world()
	_place(0, "sentry", Vector2i(-2, 1))
	var target := _spawn(1, "hulk", Vector3(-2, 0.5, 0))
	m.time_scale = 0.0
	fired = await _run_until(func() -> bool: return shots.get_child_count() > 0, 30)
	check(not fired and target.health.ratio() == 1.0, "a paused match fires nothing")
	m.time_scale = 1.0
	fired = await _run_until(func() -> bool: return shots.get_child_count() > 0, 60)
	check(fired, "towers resume firing when the match resumes")

	# 4. Modifiers ride on the projectile: frost slows, cannon splashes.
	_fresh_world()
	_place(0, "frost", Vector2i(-2, 1))
	var chilled := _spawn(1, "hulk", Vector3(-2, 0.5, 0))
	var slowed := await _run_until(func() -> bool: return chilled.slow > 0.0, 150)
	check(slowed and is_equal_approx(chilled.slow_factor, 0.55), "frost projectiles slow the troop they hit")
	_fresh_world()
	_place(0, "cannon", Vector2i(-2, 1))
	var front := _spawn(1, "hulk", Vector3(-2, 0.5, 0))
	var beside := _spawn(1, "hulk", Vector3(-2, 0.5, 0.9))
	var ally := _spawn(0, "hulk", Vector3(-2, 0.5, -0.9))
	var splashed := await _run_until(func() -> bool: return front.health.ratio() < 1.0 and beside.health.ratio() < 1.0, 150)
	check(splashed, "cannon projectiles splash onto nearby enemies")
	check(ally.health.ratio() == 1.0, "splash spares friendly troops")

	# 5. A troop that walks into range is picked up by the Range sphere.
	_fresh_world()
	_place(0, "sentry", Vector2i(-2, 1))
	var walker := _spawn(1, "hulk", Vector3(12, 0.5, 0))
	await _frames(5)
	check(shots.get_child_count() == 0, "no shots before the troop is in range")
	walker.position = Vector3(-1, 0.5, 0)
	fired = await _run_until(func() -> bool: return shots.get_child_count() > 0, 60)
	check(fired, "entering the Range sphere starts the tower firing")

	_clear_world()
	board.queue_free()
	await process_frame
	print("COMBAT SCENE TEST TOTAL: %d/%d passed | %d failed" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)


func _fresh_world() -> void:
	_clear_world()
	m = Match.new(board, 0, 42)
	m.ai_enabled = false
	m.skip_prep()
	world = Node3D.new()
	root.add_child(world)
	shots = Node3D.new()
	world.add_child(shots)
	troop_nodes.clear()


func _clear_world() -> void:
	if is_instance_valid(world):
		world.free()


func _place(side: int, kind: String, cell: Vector2i) -> Node3D:
	m.players[side].money = 9999
	m.buy_tower(side, kind, cell)
	var tower := TowerScene.instantiate()
	world.add_child(tower)
	tower.setup(m, m.towers[-1], shots)
	return tower


func _spawn(side: int, kind: String, at: Vector3) -> Dictionary:
	m._spawn(side, kind)
	var record: Dictionary = m.troops[-1]
	record.position = at
	var troop := TroopScene.instantiate()
	world.add_child(troop)
	troop.sync(record)
	troop_nodes[record.id] = troop
	return record


## Keeps troop nodes on their (stationary) records and removes dead ones,
## the part main's _sync_actors normally does.
func _sync_troops() -> void:
	for id in troop_nodes.keys():
		var record: Dictionary = m.get_troop(id)
		if record.is_empty():
			troop_nodes[id].queue_free()
			troop_nodes.erase(id)
		else:
			troop_nodes[id].sync(record)


func _frames(count: int) -> void:
	for i in count:
		_sync_troops()
		await physics_frame


func _run_until(condition: Callable, max_frames: int) -> bool:
	for i in max_frames:
		_sync_troops()
		await physics_frame
		if condition.call():
			return true
	return false
