extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var game = load("res://scenes/troop/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.sound_enabled = false
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-menu.png")
	game.start_match({"difficulty": 1})
	game.tower_kind = "sentry"
	game.place_tower(Vector2i(-3,1))
	game.place_tower(Vector2i(-5,-1))
	game.tower_kind = "cannon"
	game.place_tower(Vector2i(-4,-2))
	game.tower_kind = "frost"
	game.place_tower(Vector2i(-2,-1))
	game.match_model.send_troop(0,"hulk",2)
	game.match_model.send_troop(0,"soldier",5)
	game.match_model.send_troop(0,"ranger",2)
	for i in range(500):
		game.match_model.step(0.05)
		game._consume_events()
		game.effects.advance(0.05)
		if i % 50 == 0: await process_frame
	for i in range(170):
		game.match_model.step(0.05)
		game._consume_events()
		game.effects.advance(0.05)
		if i % 30 == 0: await process_frame
	game._sync_actors()
	game.tower_kind = "sentry"
	game._update_hud()
	game.hud.toast.hide()
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-battle.png")
	game.queue_free()
	await process_frame
	quit()
