extends SceneTree
var failures := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run_checks")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func run_checks() -> void:
	var game = load("res://scenes/troop/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.sound_enabled = false
	game.save_path = "res://tests/.validation_profile.json"
	game.profile = {"wins": 0, "losses": 0, "draws": 0, "rating": 1000, "matches": 0}
	check(game.has_node("MockBase") and game.has_node("EnemyBase/MockBase2"), "Original base meshes retained")
	check(game.has_node("CanvasLayer/HUD/BuyTowerButton"), "Original purchase UI retained")
	check(game.hud.menu_layer.visible and not game.playing, "Menu starts with frozen arena")
	game.hud.action.emit("start", {"difficulty": 1})
	check(game.playing and game.match_model.phase == "prep", "Menu starts a preparation phase")
	check(game.match_model.players[0].money == 500, "Original starting money retained")
	game.hud.buy_button.pressed.emit()
	check(game.placing_tower, "Buy Tower button enters placement")
	check(not game.place_tower(Vector2i(2, 1)), "Cannot place in enemy territory")
	check(not game.place_tower(Vector2i(-2, 0)), "Cannot block route")
	check(game.place_tower(Vector2i(-3, 1)), "Original grid accepts tower")
	check(game.match_model.players[0].money == 450, "Basic tower costs50")
	check(game.tower_nodes.size() == 1, "Reusable tower scene is instantiated")
	check(not game.place_tower(Vector2i(-3, 1)), "Occupancy enforced")
	game.hud.action.emit("cancel", null)
	check(not game.placing_tower, "Cancel exits placement")
	game.hud.send_button.pressed.emit()
	check(game.match_model.players[0].money == 440, "Basic troop costs10")
	check(game.match_model.queues[0].size() == 1, "Troop queued during preparation")
	game._action("skip")
	game._process(0.05)
	check(game.troop_nodes.size() >= 1, "Reusable troop scene instantiated after preparation")
	game._set_pause(true)
	var time: float = game.match_model.elapsed
	game._process(0.05)
	check(game.match_model.elapsed == time, "Pause freezes both sides")
	game._action("resume")
	game._action("speed")
	game._process(0.05)
	check(absf(game.match_model.elapsed - time - 0.1) < 0.0001, "2x speed advances both sides equally")
	game._action("help_pause", true)
	game._process(0.05)
	check(game.paused, "Help pauses the opponent too")
	game._action("help_pause", false)
	check(not game.paused, "Closing help restores play")
	game.selected = game.match_model.towers[0].id
	game._action("upgrade")
	check(game.match_model.get_tower(game.selected).level == 2, "Upgrade through HUD action")
	game._action("target")
	game._action("sell")
	check(game.match_model.get_tower(1).is_empty() and game.selected == -1, "Selling updates scene and selection")
	for i in range(100):
		game._process(0.05)
		if i % 20 == 0: await process_frame
	check(game.match_model.players[1].spent > 0, "AI buys units from its budget")
	game.match_model.phase = "ended"
	game.match_model.winner = 0
	game._finish_match()
	check(game.profile.wins == 1 and game.profile.rating == 1025, "Victory updates local record")
	check(game.hud.result_layer.visible, "End of duel presents results")
	game.profile.wins = 0
	game._load_profile()
	check(game.profile.wins == 1, "Local profile persists and reloads")
	game._finish_match()
	check(game.profile.matches == 1, "Result recorded once")
	game._action("restart")
	check(game.match_model.phase == "prep" and game.tower_nodes.is_empty() and game.troop_nodes.is_empty(), "Restart resets battle actors")
	check(not game.paused and game.speed == 1 and not game.hud.result_layer, "Restart clears overlays and speed")
	DirAccess.remove_absolute(game.save_path)
	game.queue_free()
	await process_frame
	print("Scene integration: ", checks, " checks / ", failures, " failures")
	quit(0 if failures == 0 else 1)
