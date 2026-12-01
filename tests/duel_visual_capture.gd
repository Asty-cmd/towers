extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var game = load("res://scenes/troop/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.sounds.enabled = false
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-menu.png")
	game.hud.menu.difficulty_picker.select(4)
	game.hud.menu.difficulty_picker.item_selected.emit(4)
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-menu-master.png")
	game.hud.menu.difficulty_picker.select(0)
	game.hud.menu.difficulty_picker.item_selected.emit(0)
	game.start_match({"difficulty": 0})
	game.tower_kind = "sentry"
	game.place_tower(Vector2i(-3,1))
	game.place_tower(Vector2i(-5,-1))
	game.tower_kind = "cannon"
	game.place_tower(Vector2i(-4,-2))
	game.tower_kind = "frost"
	game.place_tower(Vector2i(-2,-1))
	for i in range(2): game.match_model.send_troop(0,"hulk")
	for i in range(5): game.match_model.send_troop(0,"soldier")
	for i in range(2): game.match_model.send_troop(0,"ranger")
	for i in range(670):
		game.match_model.step(0.05)
		game._consume_events()
		game.effects.advance(0.05)
		if i % 50 == 0: await process_frame
	game._show_selection()
	game.tower_kind = "sentry"
	game._update_hud()
	game.hud.toast.hide()
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-battle.png")
	game._set_pause(true)
	game._update_hud()
	var target: Node3D = null
	for troop in game.match_model.troops:
		if troop.side == 1 and troop.cell_index >= 0:
			target = troop
			break
	if target == null:
		game.match_model._spawn(1, "ranger")
		target = game.match_model.troops[-1]
		target.position = Vector3(5, 0.5, 0.9)
		target.health.take_damage(10.0)
		game._show_selection()
	var mouse: Vector2 = game.camera.unproject_position(target.position)
	game._update_inspection(mouse)
	game._update_hud()
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://duel-paused-inspection.png")
	game.queue_free()
	await process_frame
	quit()
