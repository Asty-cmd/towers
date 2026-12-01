extends SceneTree
const Repository = preload("res://game/duel_sql.gd")
const TEST_DATABASE_PATH := "user://duel_scene_test.sqlite"
var failures := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run_checks")

func check(condition: bool, message: String, expected = null, actual = null) -> void:
	checks += 1

	if condition:
		print("  PASS: %s" % message)
	else:
		failures += 1
		if expected != null or actual != null:
			print("  FAIL: %s | expected: %s | actual: %s" % [
				message, str(expected), str(actual)
			])
		else:
			print("  FAIL: %s" % message)

func tap(game: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._unhandled_input(event)

func run_checks() -> void:
	_remove_test_database()
	var game = load("res://scenes/troop/main.tscn").instantiate()
	game.profile_repository = Repository.new(TEST_DATABASE_PATH)
	check(game.profile.elo == 200, "New profiles start at200 ELO")
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.sounds.enabled = false
	game.profile = {"wins": 0, "losses": 0, "draws": 0, "elo": 200, "matches": 0}
	check(game.has_node("MockBase") and game.has_node("EnemyBase/MockBase2"), "Original bases retained")
	check(game.has_node("CanvasLayer/HUD/PurchaseControls/BuyTowerButton"), "Original purchase UI retained")
	check(game.hud.menu.visible and not game.playing, "Menu starts with frozen arena")
	check(game.hud.menu.sound_button.is_visible_in_tree(), "Sound control visible in menu")
	check(not game.hud.menu.difficulty_picker.disabled, "Difficulty can be chosen before starting")
	game._update_hud()
	game.hud.show_menu(game.profile)
	check(game.hud.menu.difficulty_picker.item_count == 5, "Five rated difficulty choices are available")
	check(game.hud.menu.difficulty_picker.selected == 0, "New menu defaults to200 ELO opponent")
	for rank in range(5):
		var title: String = game.hud.menu.difficulty_picker.get_item_text(rank)
		check(title.contains(game.Rules.DIFFICULTIES[rank]) and title.contains(str(200 * (rank + 1))) and title.contains("ELO"), "Difficulty name shows opponent ELO")
		game.hud.menu.difficulty_picker.select(rank)
		game.hud.menu.difficulty_picker.item_selected.emit(rank)
		check_preview(game, rank)
	game.hud.menu.difficulty_picker.select(0)
	game.hud.menu.difficulty_picker.item_selected.emit(0)
	game.hud.action.emit("start", {"difficulty": 0})
	game.match_model.ai_enabled = false
	check(game.playing and game.match_model.phase == "prep", "Menu starts preparation")
	check(game.match_model.players[0].money == 500, "Original starting funds retained")
	check(not game.hud.menu.sound_button.is_visible_in_tree(), "Sound control hidden from game page")
	check(game.hud.menu.is_ancestor_of(game.hud.menu.sound_button), "Sound button belongs to menu")
	check(game.hud.header.menu_button.text == "☰", "Menu uses hamburger icon")
	check(not _has_visible_button(game.hud, "?"), "No help button on game page")
	check(not _has_visible_button(game.hud, "How to play"), "How to play belongs only to menu")
	game.hud.purchase_controls.buy_button.pressed.emit()
	check(game.placing_tower, "Buy Tower enters placement")
	check(not game.place_tower(Vector2i(2, 1)), "Enemy territory rejected")
	check(not game.place_tower(Vector2i(-3, 0)), "Route remains clear")
	check(game.place_tower(Vector2i(-4, 1)), "Tower placed on original grid")
	check(game.match_model.players[0].money == 450, "Basic tower costs50")
	check(game.match_model.towers.size() == 1 and game.match_model.towers[0].node.get_parent() == game, "Reusable tower scene instantiated")
	check(not game.place_tower(Vector2i(-4, 1)), "Occupancy enforced")
	game.hud.action.emit("cancel", null)
	check(not game.placing_tower, "Cancel exits placement")
	game.hud.purchase_controls.send_button.pressed.emit()
	game.hud.purchase_controls.send_button.pressed.emit()
	game.hud.purchase_controls.send_button.pressed.emit()
	check(game.match_model.players[0].money == 420, "Each send press charges exactly one troop")
	var on_lane: Array = game.match_model.troops.filter(func(troop: Node) -> bool: return troop.cell_index >= 0 and troop.visible)
	check(game.match_model.troop_counts(0) == 3 and on_lane.size() == 1, "Rapid repeated sends: one troop takes the spawn cell, the rest queue at the base")
	var prep_positions: Array = []
	for troop in game.match_model.troops: prep_positions.append(troop.position)
	game._process(0.05)
	var unchanged := true
	for index in range(prep_positions.size()):
		unchanged = unchanged and game.match_model.troops[index].position == prep_positions[index]
	check(unchanged, "Immediately spawned preparation troops wait for battle")
	check(not _has_text(game.hud, "troops queued") and not _has_text(game.hud, "One troop per press · No cooldown"), "Unnecessary send-button helper text removed")
	for kind in game.Rules.TOWERS:
		game._action("tower_kind", kind)
		check(game.hud.purchase_controls.tip_label.text == game.Rules.TOWERS[kind].description, "Build selection shows tower description: " + kind)
	game._action("buy")
	check(game.hud.purchase_controls.tip_label.text == game.Rules.TOWERS[game.tower_kind].description, "Placement mode keeps chosen tower description")
	game._action("cancel")
	var troop_types := ["soldier", "runner", "hulk", "sapper", "ranger"]
	for index in range(5):
		tap(game, KEY_5 + index)
		check(game.troop_kind == troop_types[index], "Hotkey %d selects troop type" % (5+index))
	tap(game, KEY_5)
	game._action("skip")
	game._process(0.05)
	check(game.match_model.troops.size() >= 1 and game.match_model.troops[0].get_parent() == game, "Paid troops deploy as troop scenes under main")
	var before_sent: int = game.match_model.players[0].sent
	game._send()
	game._send()
	check(game.match_model.players[0].sent == before_sent + 2, "Combat also permits immediate repeated sends")
	game.selected = game.match_model.towers[0].id
	game._action("upgrade")
	check(game.match_model.get_tower(game.selected).level == 2, "Upgrade from HUD action")
	game._action("research", "fortify")
	game._update_hud()
	check(not game.hud.header.player_bar.show_percentage and not game.hud.header.enemy_bar.show_percentage, "Base bars hide percentage text")
	check(_has_text(game.hud, "500 / 500"), "Base health displayed as remaining and maximum HP")
	game._set_pause(true)
	game._update_hud()
	var time: float = game.match_model.elapsed
	var money: float = game.match_model.players[0].money
	game._process(0.05)
	check(game.match_model.elapsed == time and game.match_model.players[0].money == money, "Pause freezes world and income")
	check(not game.hud.menu.visible and not game.hud.help_overlay.visible, "Pause opens no menu or help overlay")
	check(game.hud.header.pause_button.text.contains("▶"), "Pause icon becomes play triangle")
	var tower: Dictionary = game.match_model.towers[0]
	var tower_mouse: Vector2 = game.camera.unproject_position(tower.position)
	var info: Dictionary = game.get_inspection_at(tower_mouse)
	check(info.get("entity_type") == "tower" and info.get("id") == tower.id, "Projected tower is hover-inspectable")
	check(absf(float(info.get("damage", 0)) - 19.8) < 0.001, "Tower hover damage includes upgrades and fortify research")
	game._update_inspection(tower_mouse)
	check(not game.inspected.is_empty() and game.match_model.elapsed == time, "Paused hover inspection changes without advancing battle")
	game._action("cancel")
	game._update_hud()
	var left_title: String = game.hud.purchase_controls.detail_label.text
	var left_stats: String = game.hud.purchase_controls.detail_stats.text
	var left_description: String = game.hud.purchase_controls.tip_label.text
	game._update_inspection(tower_mouse)
	game._update_hud()
	check(game.hud.inspection.visible, "Tower hover still shows the popup")
	check(game.hud.purchase_controls.detail_label.text == left_title and game.hud.purchase_controls.detail_stats.text == left_stats and game.hud.purchase_controls.tip_label.text == left_description, "Tower hover does not replace build-selection text")
	game.match_model.buy_research(1, "army")
	game.match_model._spawn(1, "ranger")
	var enemy: Node3D = game.match_model.troops[-1]
	enemy.position = Vector3(6, 0.5, 0.9)
	enemy.health.take_damage(13.0)
	game._show_selection()
	var enemy_mouse: Vector2 = game.camera.unproject_position(enemy.position)
	info = game.get_inspection_at(enemy_mouse)
	check(info.get("entity_type") == "troop" and info.get("side") == 1, "Enemy troop can be hover-inspected")
	check(absf(float(info.get("hp", 0)) - enemy.health.health) < 0.001, "Enemy hover reports remaining health")
	check(absf(float(info.get("damage", 0)) - enemy.damage) < 0.001, "Enemy hover reports effective attack damage")
	game._update_inspection(enemy_mouse)
	game._update_hud()
	check(game.inspected.get("id") == enemy.id, "Hover moves between units while paused")
	check(game.hud.inspection.visible and game.hud.purchase_controls.detail_label.text == left_title and game.hud.purchase_controls.detail_stats.text == left_stats, "Troop hover is popup-only and preserves tower text")
	check(game.match_model.elapsed == time, "Inspecting enemy leaves simulation frozen")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = enemy_mouse
	game._unhandled_input(click)
	check(game.inspected_target == enemy.id and game.inspected_type == "troop", "Enemy troop click remains inspectable while paused")
	game._update_inspection(Vector2(20, 300))
	game._update_hud()
	check(game.hud.purchase_controls.detail_label.text.contains("Enemy") and game.hud.purchase_controls.detail_stats.text.contains("Damage"), "Clicked enemy keeps health and damage in details after pointer leaves")
	check(game.match_model.elapsed == time, "Paused enemy click does not advance world")
	game._action("cancel")
	game._update_inspection(Vector2(20, 300))
	check(game.inspected.is_empty(), "Leaving actors clears hover inspection")
	var snapshots := [game.match_model.players.duplicate(true), game.match_model.troops.duplicate(true)]
	for key in [KEY_Q, KEY_W, KEY_E]: tap(game, key)
	check(snapshots[0] == game.match_model.players and snapshots[1] == game.match_model.troops, "QWE do not activate removed abilities")
	game._action("resume")
	game._update_hud()
	check(not game.paused and not game.hud.header.pause_button.text.contains("▶"), "Resume restores pause-bars icon")
	var sounds = game.sounds
	var cooldown := sounds.get_node("AttackCooldown") as Timer
	var tower_sound := sounds.get_node("Attacks/Tower") as AudioStreamPlayer
	var troop_sound := sounds.get_node("Attacks/Troop") as AudioStreamPlayer
	var hulk_sound := sounds.get_node("Attacks/Hulk") as AudioStreamPlayer
	var invalid_order := sounds.get_node("Cues/InvalidOrder") as AudioStreamPlayer
	check(tower_sound.stream != null and troop_sound.stream != null, "Attack players have scene-assigned clips")
	sounds.enabled = true
	check(game._play_attack("tower") and tower_sound.playing, "Friendly tower attack plays its sound node")
	check(not game._play_attack("troop"), "Dense attacks share a playback cooldown")
	game._set_pause(true)
	check(tower_sound.stream_paused and not game._play_attack("tower"), "Pause suspends active attack sounds and blocks new attacks")
	game._set_pause(false)
	# Allow the shared cooldown to elapse without advancing the duel.
	await cooldown.timeout
	check(game._play_attack("troop", "hulk") and hulk_sound.playing and is_equal_approx(hulk_sound.pitch_scale, 0.85),
		"Heavy troop attack uses the lower-pitched sound node")
	sounds.reset_attacks()
	check(not game._play_attack("base"), "Base attacks do not produce additional sounds")
	game._play_attack("tower")
	sounds.play(^"InvalidOrder")
	check(invalid_order.playing, "A cue plays directly by its scene node name")
	game._action("sound")
	check(not tower_sound.playing and not invalid_order.playing and not game._play_attack("troop"),
		"Sound toggle stops active cues and attacks and blocks new playback")
	game._action("sound")
	sounds.reset_attacks()
	game.match_model.events.append({"type":"shot", "source_type":"tower", "side":0, "from":Vector3(0,1,0), "to":Vector3(1,1,0)})
	game._consume_events()
	check(tower_sound.playing, "Actual attack event consumption plays its sound node")
	sounds.enabled = false
	snapshots = [game.match_model.players.duplicate(true), game.match_model.troops.duplicate(true)]
	for key in [KEY_Q, KEY_W, KEY_E]: tap(game, key)
	check(snapshots[0] == game.match_model.players and snapshots[1] == game.match_model.troops, "QWE have no effect in active battle")
	game._action("speed")
	time = game.match_model.elapsed
	game._process(0.05)
	check(absf(game.match_model.elapsed - time - 0.1) < 0.0001, "2x speed advances both sides equally")
	game._action("menu")
	time = game.match_model.elapsed
	game._process(0.05)
	check(game.hud.menu.visible and game.match_model.elapsed == time, "Hamburger menu freezes current match")
	check(game.hud.menu.sound_button.is_visible_in_tree(), "Sound available inside match menu")
	check(game.hud.menu.difficulty_picker.disabled and game.hud.menu.difficulty_picker.selected == game.difficulty, "Enemy difficulty is locked after starting")
	game._action("resume")
	check(not game.hud.menu.visible and game.playing, "Resume preserves existing match")
	game.selected = tower.id
	game._action("sell")
	check(game.match_model.get_tower(tower.id).is_empty() and game.selected == -1, "Sell clears scene selection")
	game.match_model.phase = "ended"
	game.match_model.winner = 0
	game._finish_match()
	check(game.profile.wins == 1 and game.profile.elo == 216, "Equal-rated win uses ELO expected-score update")
	check(game.hud.result.visible and _has_text(game.hud.result, "ELO"), "Result shows ELO")
	game.profile.wins = 0
	game.profile = game.profile_repository.load_profile()
	check(game.profile.wins == 1 and game.profile.elo == 216, "ELO profile persists and reloads")
	game._finish_match()
	check(game.profile_repository.load_profile().matches == 1, "Match result recorded once")
	var match_history: Array[Dictionary] = game.profile_repository.load_match_history()
	check(
		match_history.size() == 1
		and match_history[0].result == "win"
		and match_history[0].elo_before == 200
		and match_history[0].elo_after == 216,
		"Completed match is persisted in the history"
	)
	game._action("restart")
	check(game.match_model.phase == "prep" and game.match_model.towers.is_empty() and game.match_model.troops.is_empty(), "Restart resets battle actors")
	check(not game.paused and game.speed == 1 and not game.hud.result.visible, "Restart clears overlays and speed")
	game.start_match({"difficulty": 4})
	check(game.difficulty == 0 and game.match_model.difficulty == 0, "Ongoing duel cannot change difficulty through start options")
	_check_sudden_death_controls(game)
	_check_elo_results(game)
	game.queue_free()
	await process_frame
	_remove_test_database()
	print("SCENE TEST TOTAL: %d/%d passed | %d failed" % [checks - failures, checks, failures])
	quit(0 if failures == 0 else 1)

func _check_sudden_death_controls(game: Node) -> void:
	game.match_model.ai_enabled = false
	game._action("skip")
	game.match_model.elapsed = 599.95
	tap(game, KEY_B)
	check(game.place_tower(Vector2i(-2, 1)) and game.placing_tower, "placement can remain active just before sudden death")
	game._process(0.05)
	game._update_hud()
	check(game.hud.header.phase_label.text == "SUDDEN DEATH" and game.hud.purchase_controls.buy_button.disabled,
		"the ten-minute transition is visible and disables Buy Tower")
	check(not game.placing_tower, "the ten-minute transition cancels active placement")
	tap(game, KEY_B)
	check(not game.placing_tower and not game.place_tower(Vector2i(-2, 2)), "sudden death blocks the build shortcut and placement")
	game.selected = game.match_model.towers[0].id
	game._update_hud()
	check(game.hud.purchase_controls.upgrade_button.visible and not game.hud.purchase_controls.upgrade_button.disabled, "tower upgrades remain available in sudden death")
	game.hud.purchase_controls.upgrade_button.pressed.emit()
	check(game.match_model.towers[0].level == 2, "the upgrade control still upgrades an existing tower")

func check_preview(game: Node, rank: int) -> void:
	var current: int = game.profile.elo
	var won: int = game.Rules.elo_after_result(current, rank, 1.0)
	var lost: int = game.Rules.elo_after_result(current, rank, 0.0)
	check(game.hud.menu.elo_preview_label.text.contains("If you win: %d ELO" % won), "Selected opponent preview shows exact winning ELO")
	check(game.hud.menu.elo_preview_label.text.contains("If you lose: %d ELO" % lost), "Selected opponent preview shows exact losing ELO")

func _check_elo_results(game: Node) -> void:
	check(game.Rules.elo_after_result(200, 0, 1.0) == 216, "Equal-rated win gains16 ELO")
	check(game.Rules.elo_after_result(200, 0, 0.0) == 184, "Equal-rated loss loses16 ELO")
	check(game.Rules.elo_after_result(100, 4, 0.0) == 100, "ELO cannot fall below100")
	check(game.Rules.elo_after_result(100000, 0, 1.0) == 100001, "ELO has no upper cap or rounded-win ceiling")
	check(game.Rules.elo_after_result(200, 4, 1.0) > game.Rules.elo_after_result(200, 0, 1.0), "Higher-rated opponents award more for a win")
	for rank in range(5):
		for result in [0, 1]:
			game.match_model.phase = "ended"
			game.start_match({"difficulty": rank})
			game.match_model.ai_enabled = false
			game.profile = {"wins":0, "losses":0, "draws":0, "elo":200, "matches":0}
			game._update_hud()
			game.hud.show_menu(game.profile, true)
			check_preview(game, rank)
			var expected: int = game.Rules.elo_after_result(200, rank, 1.0 if result == 0 else 0.0)
			game.hud.hide_menu()
			game.match_model.phase = "ended"
			game.match_model.winner = result
			game._finish_match()
			check(game.profile.elo == expected, "Actual result matches preview at rank%d result%d" % [rank,result])
			var saved_profile: Dictionary = game.profile_repository.load_profile()
			check(saved_profile.elo == expected, "Saved ELO matches preview at rank%d result%d" % [rank,result])

func _remove_test_database() -> void:
	if FileAccess.file_exists(TEST_DATABASE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DATABASE_PATH))

func _has_text(node: Node, text: String) -> bool:
	if node is Label and node.text.contains(text): return true
	for child in node.get_children():
		if _has_text(child, text): return true
	return false

func _has_visible_button(node: Node, text: String) -> bool:
	if node is Button and node.is_visible_in_tree() and node.text == text: return true
	for child in node.get_children():
		if _has_visible_button(child, text): return true
	return false
