extends Node3D
## The original main scene remains the arena; the match model owns fair rules.
const Match = preload("res://game/duel_match.gd")
const Rules = preload("res://game/duel_rules.gd")
const TROOP_SCENES := {
	"soldier": preload("res://scenes/troop/troop.tscn"),
	"runner": preload("res://scenes/troop/runner.tscn"),
	"hulk": preload("res://scenes/troop/guardian.tscn"),
	"sapper": preload("res://scenes/troop/sapper.tscn"),
	"ranger": preload("res://scenes/troop/ranger.tscn"),
}
const TowerScene = preload("res://scenes/tower/tower.tscn")
const Effects = preload("res://game/battle_effects.gd")

var match_model: RefCounted
var playing := false
var paused := false
var menu_previous_pause := false
var speed := 1
var difficulty := 0
var tower_kind := "sentry"
var troop_kind := "soldier"
var placing_tower := false
var selected := -1
var inspected: Dictionary = {}
var inspected_target := -1
var inspected_type := ""
var tower_nodes: Dictionary = {}
var troop_nodes: Dictionary = {}
var profile := {"wins": 0, "losses": 0, "draws": 0, "elo": Rules.STARTING_ELO, "matches": 0}
var save_path := "user://frontline_duel_profile.json"
var result_saved := false
var ui_timer := 0.0
var sound_enabled := true
var tone_player: AudioStreamPlayer
var attack_voices: Array[AudioStreamPlayer] = []
var attack_tones: Dictionary = {}
var _attack_voice_index := 0
var _attack_sound_timer := 0.0
var preview: MeshInstance3D
var range_ring: MeshInstance3D
var grid: Node3D
var effects: Node3D
## Parent for tower projectiles in flight; cleared when a match restarts.
var projectiles: Node3D
var tones: Dictionary = {}
@onready var hud: Control = $CanvasLayer/HUD
@onready var camera: Camera3D = $Camera3D
## The level (level/board.gd on a GridMap). Swap the Board node in main.tscn
## for another painted level and the rules, AI and troop paths follow it.
@onready var board: GridMap = $Board

func _ready() -> void:
	_load_profile()
	_setup_arena()
	hud.action.connect(_action)
	match_model = Match.new(board, difficulty)
	_update_hud()
	hud.show_menu(profile)

func _setup_arena() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("494949")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color.WHITE
	settings.ambient_light_energy = 0.65
	environment.environment = settings
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-65, -25, 0)
	light.light_energy = 0.65
	light.shadow_enabled = true
	add_child(light)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 50.0
	camera.position = Vector3(0, 28, 16.2)
	camera.look_at(Vector3.ZERO)
	camera.v_offset = -1.5
	# The ground, lane and build pads are painted tiles on the Board GridMap.
	# Placement mode outlines the player's own pads, read from the board.
	grid = Node3D.new()
	add_child(grid)
	for cell in board.pad_cells(0):
		var center: Vector3 = board.cell_to_world(cell)
		for edge in [Vector3(0, 0, -0.97), Vector3(0, 0, 0.97), Vector3(-0.97, 0, 0), Vector3(0.97, 0, 0)]:
			var size := Vector3(1.94, 0.015, 0.035) if edge.x == 0 else Vector3(0.035, 0.015, 1.94)
			_box(size, center + edge + Vector3.UP * 0.015, Color("6f7d8c"), grid)
	grid.hide()
	preview = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1, 3, 1)
	preview.mesh = mesh
	preview.material_override = _material(Color(0.18, 0.6, 0.2, 0.5))
	add_child(preview)
	preview.hide()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.985
	ring.outer_radius = 1.0
	ring.rings = 64
	ring.ring_segments = 6
	range_ring = MeshInstance3D.new()
	range_ring.mesh = ring
	range_ring.material_override = _material(Color(0.65, 0.75, 0.9, 0.35))
	add_child(range_ring)
	range_ring.hide()
	effects = Effects.new()
	add_child(effects)
	projectiles = Node3D.new()
	projectiles.name = "Projectiles"
	add_child(projectiles)
	tone_player = AudioStreamPlayer.new()
	tone_player.volume_db = -20
	add_child(tone_player)

	if DisplayServer.get_name() != "headless":
		for event in ["buy", "send", "end", "error"]:
			tones[event] = _make_tone({"buy": 440.0, "send": 280.0, "end": 660.0, "error": 110.0}[event])
	attack_tones = {"tower": _make_attack_tone(210.0, 0.16, 0.28), "troop": _make_attack_tone(480.0, 0.09, 0.12)}
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -23.0
		add_child(voice)
		attack_voices.append(voice)

func _apply_base_materials(parent: Node, color: Color) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D:
			child.material_override = _material(color)
		_apply_base_materials(child, color)

func start_match(options: Dictionary = {}) -> void:
	if not playing or match_model == null or match_model.phase == "ended":
		difficulty = clampi(int(options.get("difficulty", 0)), 0, Rules.DIFFICULTIES.size() - 1)
	for voice in attack_voices:
		voice.stop()
		voice.stream_paused = false
	_attack_sound_timer = 0.0
	for actor in tower_nodes.values() + troop_nodes.values(): actor.queue_free()
	tower_nodes.clear()
	troop_nodes.clear()
	effects.clear()
	for shot in projectiles.get_children(): shot.queue_free()
	match_model = Match.new(board, difficulty)
	playing = true
	paused = false
	result_saved = false
	speed = 1
	placing_tower = false
	selected = -1
	inspected_target = -1
	inspected_type = ""
	inspected.clear()
	hud.hide_menu()
	hud.set_paused(false)
	hud.notify_message("25 seconds to prepare. Buy towers and deploy troops for the opening push.")
	_update_hud()

func _process(delta: float) -> void:
	if not is_instance_valid(hud) or match_model == null: return
	_attack_sound_timer = maxf(0.0, _attack_sound_timer - delta)
	var running: bool = playing and not paused and match_model.phase != "ended"
	# Towers and projectiles run on their own clocks; this keeps them in step
	# with the game speed and frozen while paused.
	match_model.time_scale = float(speed) if running else 0.0
	if running:
		for tick in range(speed):
			match_model.step(minf(delta, 0.05))
			_consume_events()
			effects.advance(minf(delta, 0.05))
		if placing_tower and match_model.is_sudden_death():
			placing_tower = false
			ui_timer = 0.0
		_sync_actors()
		if match_model.phase == "ended": _finish_match()
	_update_preview()
	_update_inspection()
	ui_timer -= delta
	if ui_timer <= 0:
		ui_timer = 0.1
		_update_hud()

func _consume_events() -> void:
	for event in match_model.events:
		if event.type == "message":
			hud.notify_message(str(event.get("text", "")))
		else:
			effects.consume(event)
			if event.type == "shot": _sound_attack(event)
	match_model.events.clear()

## Creates and removes actor scenes as the match adds and removes towers and
## troops (main is the factory for views). Towers then update and fight on
## their own; troops are still positioned from their match records here.
func _sync_actors() -> void:
	var alive_towers: Dictionary = {}
	for tower in match_model.towers:
		alive_towers[tower.id] = true
		if not tower_nodes.has(tower.id):
			var actor := TowerScene.instantiate()
			add_child(actor)
			actor.setup(match_model, tower, projectiles)
			actor.fired.connect(_on_tower_fired)
			tower_nodes[tower.id] = actor
		tower_nodes[tower.id].set_selected(tower.id == selected or tower.id == inspected_target)
	for id in tower_nodes.keys():
		if not alive_towers.has(id):
			tower_nodes[id].queue_free()
			tower_nodes.erase(id)
			if id == selected: selected = -1
## troop spawning
	var alive_troops: Dictionary = {}
	for troop in match_model.troops:
		alive_troops[troop.id] = true

		if not troop_nodes.has(troop.id):
			var kind: String = troop.get("kind", "soldier")
			var scene: PackedScene = TROOP_SCENES.get(
				kind,
				TROOP_SCENES["soldier"]
			)
			var actor := scene.instantiate()
			add_child(actor)
			troop_nodes[troop.id] = actor

		troop_nodes[troop.id].sync(troop)

	for id in troop_nodes.keys():
		if not alive_troops.has(id):
			troop_nodes[id].queue_free()
			troop_nodes.erase(id)

func _on_tower_fired(tower: Dictionary) -> void:
	_sound_attack({"type": "shot", "source_type": "tower", "kind": tower.get("kind", ""), "side": tower.get("side", 0)})

func _choose_build() -> void:
	if not _can_command() or match_model.is_sudden_death(): return
	placing_tower = not placing_tower
	selected = -1
	inspected_target = -1
	if placing_tower: hud.notify_message("Place on your half. The center route and enemy territory are reserved.")
	_update_hud()

func place_tower(cell: Vector2i) -> bool:
	if not _can_command() or match_model.is_sudden_death(): return false
	if not match_model.buy_tower(0, tower_kind, cell):
		hud.notify_message("Cannot build here: check your territory, the route, occupancy and funds.", Color("efb3a9"))
		_play("error")
		return false
	_play("buy")
	if match_model.players[0].money < Rules.TOWERS[tower_kind].cost: placing_tower = false
	_sync_actors()
	_update_hud()
	return true

func _send() -> void:
	if not _can_command(): return
	if match_model.send_troop(0, troop_kind):
		_play("send")
		_sync_actors()
	else:
		hud.notify_message("Order unavailable. Check funds and deployment capacity.", Color("efb3a9"))
		_play("error")
	_update_hud()

func _can_command() -> bool:
	return playing and not paused and not hud.menu_layer.visible and match_model.phase != "ended"

func _action(command: String, payload: Variant = null) -> void:
	match command:
		"start": start_match(payload)
		"tower_kind": tower_kind = str(payload)
		"troop_kind": troop_kind = str(payload)
		"buy": _choose_build()
		"send": _send()
		"cancel":
			placing_tower = false
			selected = -1
			inspected_target = -1
			inspected_type = ""
			inspected.clear()
		"upgrade", "sell", "target":
			if not _can_command() or selected < 0: return
			if command == "target": match_model.cycle_target(0, selected)
			elif command == "sell":
				if match_model.sell_tower(0, selected): selected = -1
			elif not match_model.upgrade_tower(0, selected): hud.notify_message("Cannot upgrade: maximum level or insufficient funds.")
			_sync_actors()
		"research":
			if _can_command() and not match_model.buy_research(0, str(payload)): hud.notify_message("Research unavailable: maximum level or insufficient funds.")
		"skip":
			if _can_command(): match_model.skip_prep()
		"speed": speed = speed % 3 + 1
		"sound":
			sound_enabled = not sound_enabled
			if not sound_enabled:
				tone_player.stop()
				for voice in attack_voices: voice.stop()
		"pause": _set_pause(not paused)
		"resume":
			if hud.menu_layer.visible:
				hud.hide_menu()
				_set_pause(menu_previous_pause)
			else: _set_pause(false)
		"restart": start_match({"difficulty": difficulty})
		"menu":
			menu_previous_pause = paused
			paused = true
			for voice in attack_voices: voice.stream_paused = true
			hud.set_paused(true)
			hud.show_menu(profile, playing and match_model.phase != "ended")
			_update_inspection()
	_update_hud()

func _set_pause(value: bool) -> void:
	if not playing or match_model.phase == "ended": return
	paused = value
	for voice in attack_voices: voice.stream_paused = value
	hud.set_paused(value)
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if not playing or match_model.phase == "ended" or hud.help_layer.visible: return
	if hud.menu_layer.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_action("resume")
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B: _choose_build()
			KEY_T: _send()
			KEY_ESCAPE:
				if not paused and (placing_tower or selected >= 0 or inspected_target >= 0): _action("cancel")
				else: _set_pause(not paused)
			KEY_SPACE:
				if match_model.phase == "prep" and not paused: _action("skip")
				else: _set_pause(not paused)
			KEY_P: _set_pause(not paused)
			KEY_F: _action("speed")
			KEY_U: _action("upgrade")
			KEY_DELETE: _action("sell")
			KEY_1, KEY_2, KEY_3, KEY_4: tower_kind = Rules.TOWERS.keys()[event.keycode - KEY_1]
			KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: troop_kind = Rules.TROOPS.keys()[event.keycode - KEY_5]
		_update_hud()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT: _action("cancel")
		if event.button_index == MOUSE_BUTTON_LEFT:
			if placing_tower and _can_command(): place_tower(_mouse_cell())
			else: _select_at(event.position)

func _mouse_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	if mouse.y < 145 or mouse.y >= 675: return Vector2i(999, 999)
	var ground := Plane(Vector3.UP, board.global_position.y)
	var hit: Variant = ground.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null: return Vector2i(999, 999)
	return board.world_to_cell(hit)

func _entity_info(entity: Dictionary, type: String) -> Dictionary:
	if entity.is_empty(): return {}
	var info := entity.duplicate()
	info["entity_type"] = type
	if type == "tower":
		var stats: Dictionary = Rules.tower_stats(entity.kind, entity.level)
		info["damage"] = match_model.tower_damage(entity)
		info["range"] = stats.range
		info["interval"] = stats.interval
		info["name"] = stats.name
	else:
		var stats: Dictionary = Rules.TROOPS[entity.kind]
		info["range"] = stats.range
		info["interval"] = stats.interval
		info["name"] = stats.name
	return info

func _find_inspected_target() -> Dictionary:
	if inspected_target < 0: return {}
	var entities: Array = match_model.towers if inspected_type == "tower" else match_model.troops
	for entity in entities:
		if entity.id == inspected_target: return _entity_info(entity, inspected_type)
	inspected_target = -1
	inspected_type = ""
	return {}

func _actor_screen_rect(actor: Node3D) -> Rect2:
	# Project the actual box, including its top. A ground-cell lookup misses
	# tall silhouettes and cannot distinguish troops standing near a tower.
	var body := actor.get_node("MeshInstance3D") as MeshInstance3D
	var bounds := body.get_aabb()
	var rect := Rect2()
	var first := true
	for i in range(8):
		var corner := bounds.position + Vector3(bounds.size.x if i & 1 else 0.0, bounds.size.y if i & 2 else 0.0, bounds.size.z if i & 4 else 0.0)
		var world_corner := body.global_transform * corner
		if camera.is_position_behind(world_corner): continue
		var point := camera.unproject_position(world_corner)
		if first:
			rect = Rect2(point, Vector2.ZERO)
			first = false
		else: rect = rect.expand(point)
	return rect.grow(4.0) if not first else Rect2()

func get_inspection_at(mouse: Vector2) -> Dictionary:
	if mouse.y < 145 or mouse.y >= 675: return {}
	var hit: Dictionary = {}
	var closest := INF
	for type in ["tower", "troop"]:
		var entities: Array = match_model.towers if type == "tower" else match_model.troops
		var nodes: Dictionary = tower_nodes if type == "tower" else troop_nodes
		for entity in entities:
			if not nodes.has(entity.id) or entity.hp <= 0: continue
			var actor: Node3D = nodes[entity.id]
			if not _actor_screen_rect(actor).has_point(mouse): continue
			var depth := camera.global_position.distance_squared_to(actor.global_position)
			if depth < closest:
				closest = depth
				hit = _entity_info(entity, type)
	return hit

func _select_at(mouse: Vector2) -> void:
	var info := get_inspection_at(mouse)
	selected = -1
	inspected_target = -1
	inspected_type = ""
	if not info.is_empty():
		if info.entity_type == "tower" and info.side == 0: selected = info.id
		else:
			inspected_target = info.id
			inspected_type = info.entity_type
	inspected = info
	_sync_actors()
	_update_hud()

func _update_inspection(mouse: Vector2 = Vector2(-1, -1)) -> void:
	if mouse == Vector2(-1, -1): mouse = get_viewport().get_mouse_position()
	if not playing or hud.menu_layer.visible or hud.help_layer.visible or match_model.phase == "ended":
		inspected = {}
		hud.show_inspection({}, mouse)
		return
	var hover := get_inspection_at(mouse)
	inspected = hover if not hover.is_empty() else _find_inspected_target()
	hud.show_inspection(hover, mouse)

func _update_preview() -> void:
	grid.visible = placing_tower and _can_command()
	preview.visible = false
	range_ring.visible = false
	if placing_tower and _can_command():
		var cell := _mouse_cell()
		if not board.has_cell(cell): return
		var center: Vector3 = board.cell_to_world(cell)
		preview.show()
		preview.position = center + Vector3.UP * Match.TOWER_HEIGHT
		var valid: bool = match_model.can_build(0, cell) and match_model.players[0].money >= Rules.TOWERS[tower_kind].cost
		preview.material_override = _material(Color(0.18, 0.6, 0.2, 0.5) if valid else Color(0.7, 0.15, 0.15, 0.5))
		range_ring.show()
		range_ring.position = center + Vector3.UP * 0.07
		range_ring.scale = Vector3.ONE * float(Rules.TOWERS[tower_kind].range)
	elif selected >= 0:
		var tower: Dictionary = match_model.get_tower(selected)
		if not tower.is_empty():
			range_ring.show()
			range_ring.position = Vector3(tower.position.x, 0.07, tower.position.z)
			range_ring.scale = Vector3.ONE * float(Rules.tower_stats(tower.kind, tower.level).range)

func _update_hud() -> void:
	if match_model == null: return
	var player: Dictionary = match_model.players[0]
	var enemy: Dictionary = match_model.players[1]
	var own_towers := 0
	for tower in match_model.towers:
		if tower.side == 0: own_towers += 1
	hud.update_state({"money": player.money, "ai_money": enemy.money, "health": player.health, "max_health": player.max_health, "enemy_health": enemy.health, "enemy_max_health": enemy.max_health, "income": player.income, "phase": match_model.phase, "sudden_death": match_model.is_sudden_death(), "prep_remaining": match_model.prep_remaining, "elapsed": match_model.elapsed, "units": match_model.troop_counts(0), "ai_units": match_model.troop_counts(1), "towers": own_towers, "ai_towers": match_model.towers.size() - own_towers, "selected": _entity_info(match_model.get_tower(selected), "tower"), "inspected": _find_inspected_target(), "building": tower_kind if placing_tower else "", "tower_kind": tower_kind, "troop_kind": troop_kind, "paused": paused, "speed": speed, "difficulty": difficulty, "stats": profile, "winner": match_model.winner, "research": match_model.research[0], "ai_status": match_model.get("ai_status"), "sound": sound_enabled})

func _finish_match() -> void:
	if result_saved: return
	result_saved = true
	placing_tower = false
	var result: int = match_model.winner
	profile.matches += 1
	if result == 0:
		profile.wins += 1
	elif result == 1:
		profile.losses += 1
	else:
		profile.draws += 1
	var actual := 1.0 if result == 0 else (0.0 if result == 1 else 0.5)
	profile.elo = Rules.elo_after_result(profile.elo, difficulty, actual)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(profile))
	_play("end")
	hud.show_result(result, {"elapsed": match_model.elapsed, "health": match_model.players[0].health, "enemy_health": match_model.players[1].health, "kills": match_model.players[0].kills, "deployed": match_model.players[0].sent, "elo": profile.elo, "stats": profile})
	_update_hud()

func _load_profile() -> void:
	if not FileAccess.file_exists(save_path): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary:
		# Preserve existing progress when upgrading from the old rating label.
		if not data.has("elo") and (data.get("rating") is float or data.get("rating") is int):
			data["elo"] = data.rating
		for key in profile:
			if data.get(key) is float or data.get(key) is int:
				profile[key] = maxi(Rules.MIN_ELO if key == "elo" else 0, int(data[key]))

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance

func _make_tone(frequency: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(4410)
	for i in range(2205):
		var sample := int(sin(TAU * frequency * i / 22050.0) * 6000 * (1.0 - float(i) / 2205))
		bytes.encode_u16(i * 2, sample & 65535)
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = bytes
	return stream

func _play(event: String) -> void:
	if sound_enabled and tones.has(event):
		tone_player.stream = tones[event]
		tone_player.play()

func _make_attack_tone(frequency: float, duration: float, noise_mix: float) -> AudioStreamWAV:
	var count := int(22050 * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var random := RandomNumberGenerator.new()
	random.seed = 180
	for i in range(count):
		var progress := float(i) / count
		phase += TAU * lerpf(frequency, frequency * 0.28, progress) / 22050.0
		var attack := minf(1.0, float(i) / 90.0)
		var envelope := attack * pow(1.0 - progress, 2.0)
		var sample := (sin(phase) * (1.0 - noise_mix) + random.randf_range(-1, 1) * noise_mix) * envelope
		bytes.encode_u16(i * 2, int(sample * 14000) & 65535)
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = bytes
	return stream

func _sound_attack(event: Dictionary) -> bool:
	var source: String = event.get("source_type", "")
	if source not in ["tower", "troop"] or not sound_enabled or not playing or paused or hud.menu_layer.visible:
		return false
	if _attack_sound_timer > 0 or attack_voices.is_empty(): return false
	# Keep a busy battle audible without layering dozens of simultaneous hits.
	_attack_sound_timer = 0.045
	var voice := attack_voices[_attack_voice_index]
	_attack_voice_index = (_attack_voice_index + 1) % attack_voices.size()
	voice.stop()
	voice.stream = attack_tones[source]
	voice.pitch_scale = 0.85 if event.get("kind", "") in ["cannon", "hulk"] else 1.0
	if DisplayServer.get_name() != "headless": voice.play()
	return true

func _exit_tree() -> void:
	if is_instance_valid(tone_player):
		tone_player.stop()
		tone_player.stream = null
	for voice in attack_voices:
		voice.stop()
		voice.stream = null
