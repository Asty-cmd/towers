extends Control
## The prototype's purchase interface, expanded for a symmetrical duel.
signal action(command: String, payload: Variant)

const Rules = preload("res://game/duel_rules.gd")
const WHITE := Color("ededed")
const MUTED := Color("c0c0c0")
const BLUE := Color("92b5d8")
const RED := Color("db9a95")
const PANEL := Color("3e3e3e")
const TOWER_KINDS := ["sentry", "cannon", "frost", "sniper"]
const TROOP_KINDS := ["soldier", "runner", "hulk", "sapper", "ranger"]

var state: Dictionary = {}
var tower_buttons: Dictionary = {}
var troop_buttons: Dictionary = {}
var research_buttons: Dictionary = {}
var ability_buttons: Dictionary = {}
var player_bar: ProgressBar
var income_label: Label
var player_label: Label
var phase_label: Label
var time_label: Label
var forces_label: Label
var queue_label: Label
var detail_label: Label
var detail_stats: Label
var tip_label: Label
var upgrade_button: Button
var sell_button: Button
var target_button: Button
var skip_button: Button
var speed_button: Button
var sound_button: Button
var amount_picker: OptionButton
var menu_layer: Control
var pause_layer: Control
var help_layer: Control
var result_layer: Control
var difficulty_picker: OptionButton
var record_label: Label
var toast: Label
var toast_serial := 0
var help_was_paused := false
var money_label: Label
var enemy_bar: ProgressBar
var enemy_label: Label
var buy_button: Button
var send_button: Button
var cancel_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prepare_original_controls()
	_build_header()
	_build_purchase_controls()
	_build_menu()
	_build_pause()
	_build_help()
	toast = _label(self, "", Vector2(340, 148), Vector2(760, 36), 17)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_stylebox_override("normal", _style(Color("303030"), Color("626262")))
	toast.hide()
	menu_layer.hide()
	pause_layer.hide()
	help_layer.hide()

func _style(fill: Color, border: Color = Color("5a5a5a"), radius: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _place(item: Control, at: Vector2, dimensions: Vector2) -> void:
	item.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	item.position = at
	item.size = dimensions

func _label(parent: Node, value: String, at: Vector2, dimensions: Vector2, font_size: int = 16, tint: Color = WHITE) -> Label:
	var label := Label.new()
	parent.add_child(label)
	_place(label, at, dimensions)
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	return label

func _paragraph(parent: Node, value: String, at: Vector2, dimensions: Vector2, font_size: int = 16, tint: Color = MUTED) -> Label:
	var label := _label(parent, value, at, dimensions, font_size, tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label

func _skin_button(button: Button, font_size: int = 16) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_disabled_color", Color("929292"))
	button.add_theme_stylebox_override("normal", _style(Color("2d2d2d")))
	button.add_theme_stylebox_override("hover", _style(Color("414141"), Color("aaaaaa")))
	button.add_theme_stylebox_override("pressed", _style(Color("202020"), Color("cccccc")))
	button.add_theme_stylebox_override("disabled", _style(Color("333333"), Color("494949")))
	button.add_theme_stylebox_override("focus", _style(Color(0,0,0,0), Color("c5c5c5")))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _button(parent: Node, value: String, at: Vector2, dimensions: Vector2, callback: Callable, font_size: int = 16) -> Button:
	var button := Button.new()
	parent.add_child(button)
	_place(button, at, dimensions)
	button.text = value
	_skin_button(button, font_size)
	button.pressed.connect(callback)
	return button

func _panel(parent: Node, at: Vector2, dimensions: Vector2, fill: Color = PANEL) -> Panel:
	var panel := Panel.new()
	parent.add_child(panel)
	_place(panel, at, dimensions)
	panel.add_theme_stylebox_override("panel", _style(fill, Color("555555")))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel

func _original(name_value: String, type_value: String) -> Control:
	var item := get_node_or_null(name_value) as Control
	if item == null:
		item = ClassDB.instantiate(type_value)
		item.name = name_value
		add_child(item)
	return item

func _prepare_original_controls() -> void:
	money_label = _original("MoneyLabel", "Label")
	enemy_bar = _original("EnemyBaseHealthBar", "ProgressBar")
	enemy_label = _original("EnemyBaseLabel", "Label")
	buy_button = _original("BuyTowerButton", "Button")
	send_button = _original("SendTroopButton", "Button")
	cancel_button = _original("CancelTowerButton", "Button")
	for button: Button in [buy_button, send_button, cancel_button]:
		for connection in button.pressed.get_connections():
			button.pressed.disconnect(connection.callable)
		_skin_button(button, 22)
	buy_button.pressed.connect(func(): action.emit("buy", null))
	send_button.pressed.connect(func(): action.emit("send", [1,3,5][amount_picker.selected]))
	cancel_button.pressed.connect(func(): action.emit("cancel", null))
	cancel_button.hide()

func _build_header() -> void:
	_place(money_label, Vector2(24, 18), Vector2(144, 43))
	money_label.add_theme_font_size_override("font_size", 32)
	money_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	income_label = _label(self, "+$8 / sec", Vector2(26, 64), Vector2(140, 24), 15, MUTED)
	player_label = _label(self, "Your Base", Vector2(188, 20), Vector2(300, 29), 22, BLUE)
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_bar = ProgressBar.new()
	add_child(player_bar)
	_place(player_bar, Vector2(188, 56), Vector2(300, 24))
	_skin_bar(player_bar, BLUE)
	_place(enemy_label, Vector2(952, 20), Vector2(300, 29))
	enemy_label.text = "Enemy Base"
	enemy_label.add_theme_font_size_override("font_size", 22)
	enemy_label.add_theme_color_override("font_color", RED)
	enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(enemy_bar, Vector2(952, 56), Vector2(300, 24))
	_skin_bar(enemy_bar, RED)
	phase_label = _label(self, "PREPARATION", Vector2(520, 20), Vector2(400, 31), 23)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label = _label(self, "25 seconds to prepare", Vector2(520, 57), Vector2(400, 25), 16, MUTED)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(self, "FRONTLINE: DUEL", Vector2(24, 107), Vector2(260, 24), 15, MUTED)
	forces_label = _label(self, "", Vector2(292, 107), Vector2(650, 24), 14, MUTED)
	speed_button = _button(self, "1x", Vector2(976, 102), Vector2(55, 32), func(): action.emit("speed", null), 14)
	sound_button = _button(self, "Sound on", Vector2(1038, 102), Vector2(100, 32), func(): action.emit("sound", null), 14)
	_button(self, "Pause", Vector2(1145, 102), Vector2(77, 32), func(): action.emit("pause", null), 14)
	_button(self, "?", Vector2(1229, 102), Vector2(35, 32), _open_help, 14)
	_button(self, "Menu", Vector2(1271, 102), Vector2(80, 32), func(): action.emit("menu", null), 14)
	skip_button = _button(self, "Ready / Skip prep [Space]", Vector2(564, 145), Vector2(312, 36), func(): action.emit("skip", null), 15)

func _skin_bar(bar: ProgressBar, tint: Color) -> void:
	bar.add_theme_stylebox_override("background", _style(Color("333333"), Color("626262")))
	bar.add_theme_stylebox_override("fill", _style(tint.darkened(0.15), tint.darkened(0.15)))
	bar.add_theme_font_size_override("font_size", 14)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_purchase_controls() -> void:
	var panel := _panel(self, Vector2(10, 682), Vector2(1420, 208))
	# Existing controls stay at the same visual prominence as in the prototype.
	move_child(panel, 0)
	_label(self, "TOWERS  /  build on your side", Vector2(26, 686), Vector2(530, 23), 13, MUTED)
	_label(self, "TROOPS  /  send toward the enemy base", Vector2(758, 686), Vector2(630, 23), 13, MUTED)
	for i in range(TOWER_KINDS.size()):
		var kind: String = TOWER_KINDS[i]
		var spec: Dictionary = Rules.TOWERS[kind]
		var button := _button(self, "%s  $%d" % [spec.get("name", kind), spec.cost], Vector2(24 + i*139, 711), Vector2(131, 31), func(): action.emit("tower_kind", kind), 14)
		button.tooltip_text = "%s\nHP %d · Damage %d · Range %.1f · Rate %.2fs\nHotkey %d" % [spec.get("description", ""), spec.get("hp", 0), spec.get("damage", 0), spec.get("range", 0), spec.get("interval", 0), i+1]
		tower_buttons[kind] = button
	for i in range(TROOP_KINDS.size()):
		var kind: String = TROOP_KINDS[i]
		var spec: Dictionary = Rules.TROOPS[kind]
		var button := _button(self, "%s  $%d" % [spec.get("name", kind), spec.cost], Vector2(756 + i*129, 711), Vector2(121, 31), func(): action.emit("troop_kind", kind), 14)
		button.tooltip_text = "%s\nHP %d · Damage %d · Speed %.1f\nPurchase cooldown: %.2fs during battle." % [spec.get("description", ""), spec.get("hp", 0), spec.get("damage", 0), spec.get("speed", 0), 0.55 if kind == "soldier" else 1.2]
		troop_buttons[kind] = button
	_place(buy_button, Vector2(405, 755), Vector2(250, 52))
	_place(cancel_button, Vector2(405, 755), Vector2(250, 52))
	cancel_button.text = "CANCEL [ESC]"
	_place(send_button, Vector2(778, 755), Vector2(250, 52))
	amount_picker = OptionButton.new()
	add_child(amount_picker)
	_place(amount_picker, Vector2(1038, 755), Vector2(80, 52))
	for amount in [1,3,5]: amount_picker.add_item("x%d" % amount)
	_skin_button(amount_picker, 19)
	amount_picker.item_selected.connect(func(index: int): action.emit("count", [1,3,5][index]))
	detail_label = _label(self, "Sentry / $50", Vector2(26, 751), Vector2(365, 25), 19)
	detail_stats = _label(self, "Place on an empty tile in your half.", Vector2(26, 780), Vector2(365, 23), 13, MUTED)
	queue_label = _paragraph(self, "", Vector2(1132, 756), Vector2(268, 54), 14, MUTED)
	upgrade_button = _button(self, "Upgrade [U]", Vector2(26, 810), Vector2(137, 29), func(): action.emit("upgrade", null), 13)
	sell_button = _button(self, "Sell [Del]", Vector2(171, 810), Vector2(105, 29), func(): action.emit("sell", null), 13)
	target_button = _button(self, "Target: First", Vector2(284, 810), Vector2(179, 29), func(): action.emit("target", null), 13)
	tip_label = _label(self, "Keep a balance between attack and defense.", Vector2(26, 809), Vector2(650, 29), 14, MUTED)
	for i in range(3):
		var kind: String = ["economy", "army", "fortify"][i]
		var button := _button(self, kind.capitalize(), Vector2(26 + i*199, 848), Vector2(189, 29), func(): action.emit("research", kind), 13)
		button.tooltip_text = Rules.RESEARCH[kind].description
		research_buttons[kind] = button
	for i in range(3):
		var kind: String = ["rally", "barrage", "repair"][i]
		var button := _button(self, ["Q  Rally", "W  Barrage", "E  Repair"][i], Vector2(778 + i*207, 848), Vector2(195, 29), func(): action.emit("ability", kind), 13)
		button.tooltip_text = "%s\nRecharge: %d simulation seconds." % [Rules.ABILITIES[kind].description, Rules.ABILITIES[kind].cooldown]
		ability_buttons[kind] = button
	_label(self, "B  Buy tower     T  Send troops     1-4  Tower type     Right click / Esc  Cancel     F  Speed", Vector2(26, 880), Vector2(1050, 18), 11, MUTED)
	_label(self, "PLAYER vs AI", Vector2(1240, 880), Vector2(160, 18), 11, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _overlay() -> Control:
	var layer := Control.new()
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.15, 0.15, 0.15, 0.88)
	return layer

func _build_menu() -> void:
	menu_layer = _overlay()
	var panel := _panel(menu_layer, Vector2(340, 175), Vector2(760, 550), Color("414141"))
	_label(panel, "FRONTLINE: DUEL", Vector2(40, 26), Vector2(680, 68), 42).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(panel, "PLAYER vs AI", Vector2(40, 99), Vector2(680, 30), 20, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paragraph(panel, "Build towers. Send troops. Destroy the opposing base.\nBoth sides earn money and pay for the same units and defenses.", Vector2(60, 154), Vector2(640, 69), 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(panel, "AI difficulty", Vector2(130, 246), Vector2(200, 35), 18, MUTED)
	difficulty_picker = OptionButton.new()
	panel.add_child(difficulty_picker)
	_place(difficulty_picker, Vector2(330, 242), Vector2(300, 44))
	for name_value in Rules.DIFFICULTIES: difficulty_picker.add_item(name_value)
	difficulty_picker.select(1)
	_skin_button(difficulty_picker, 20)
	_button(panel, "START DUEL", Vector2(160, 316), Vector2(440, 58), func(): action.emit("start", {"difficulty": difficulty_picker.selected}), 24)
	_button(panel, "How to play", Vector2(160, 394), Vector2(440, 42), _open_help, 18)
	record_label = _label(panel, "", Vector2(40, 466), Vector2(680, 35), 17, MUTED)
	record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_pause() -> void:
	pause_layer = _overlay()
	var panel := _panel(pause_layer, Vector2(480, 220), Vector2(480, 450), Color("414141"))
	_label(panel, "PAUSED", Vector2(30, 25), Vector2(420, 52), 35).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paragraph(panel, "Take your time. The AI pauses with you.", Vector2(40, 103), Vector2(400, 54), 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(panel, "Resume", Vector2(50, 183), Vector2(380, 50), func(): action.emit("resume", null), 22)
	_button(panel, "Restart duel", Vector2(50, 251), Vector2(380, 45), func(): action.emit("restart", null), 20)
	_button(panel, "How to play", Vector2(50, 312), Vector2(380, 40), _open_help, 18)
	_button(panel, "Main menu", Vector2(50, 368), Vector2(380, 40), func(): action.emit("menu", null), 18)

func _build_help() -> void:
	help_layer = _overlay()
	var panel := _panel(help_layer, Vector2(220, 125), Vector2(1000, 650), Color("414141"))
	_label(panel, "HOW TO PLAY", Vector2(36, 24), Vector2(928, 48), 32)
	_paragraph(panel, "Your base is on the left. The AI's base is on the right. Spend the same currency on both offense and defense. The first base to reach zero health loses.", Vector2(36, 90), Vector2(928, 70), 20)
	_paragraph(panel, "BUILD & DEFEND\n\nChoose a tower, then Buy Tower [B].\nClick an empty tile in your left half.\nThe preview turns green when placement is valid.\nThe middle route must stay clear.\nRight click / Esc cancels building.\n\nClick a tower to inspect it, upgrade [U],\nsell [Delete], or change target priority.", Vector2(36, 191), Vector2(446, 281), 17)
	_paragraph(panel, "SEND & ATTACK\n\nChoose a troop and squad size, then Send [T].\nDuring preparation, purchases wait in a queue.\nAfter 25 seconds, both armies enter battle.\nTroops fight enemies, towers and the base.\n\nQ  Rally     W  Barrage     E  Repair\nF  Speed     P / Esc  Pause\nSpace  Skip preparation / pause battle", Vector2(518, 191), Vector2(446, 281), 17)
	_paragraph(panel, "Income arrives continuously during combat. Research improves your economy, army and fortifications. After three minutes, overtime increases income and makes bases vulnerable.", Vector2(36, 494), Vector2(928, 72), 17, MUTED)
	_button(panel, "Back to game", Vector2(674, 586), Vector2(290, 40), _close_help, 18)

func _open_help() -> void:
	help_was_paused = bool(state.get("paused", false))
	help_layer.show()
	move_child(help_layer, get_child_count()-1)
	if not menu_layer.visible: action.emit("help_pause", true)

func _close_help() -> void:
	help_layer.hide()
	if not menu_layer.visible: action.emit("help_pause", help_was_paused)

func show_menu(stats: Dictionary) -> void:
	menu_layer.show()
	pause_layer.hide()
	help_layer.hide()
	if is_instance_valid(result_layer):
		result_layer.queue_free()
		result_layer = null
	record_label.text = "%d wins  /  %d losses  /  %d draws    |    Rating %d" % [stats.get("wins", 0), stats.get("losses", 0), stats.get("draws", 0), stats.get("rating", 1000)]
	toast.hide()

func hide_menu() -> void:
	menu_layer.hide()
	pause_layer.hide()
	help_layer.hide()
	if is_instance_valid(result_layer):
		result_layer.queue_free()
		result_layer = null

func set_paused(value: bool) -> void:
	pause_layer.visible = value and not menu_layer.visible and not is_instance_valid(result_layer)
	if pause_layer.visible: move_child(pause_layer, get_child_count()-1)

func update_state(s: Dictionary) -> void:
	state = s
	var phase: String = s.get("phase", "prep")
	var active: bool = phase in ["prep", "battle", "overtime"]
	var credits: float = s.get("money", 0)
	var tower_kind: String = s.get("tower_kind", "sentry")
	var troop_kind: String = s.get("troop_kind", "soldier")
	var building: String = s.get("building", "")
	var count: int = s.get("count", 1)
	money_label.text = "$%d" % int(credits)
	income_label.text = "+$%s / sec" % str(s.get("income", 8))
	player_bar.max_value = s.get("max_health", 500)
	player_bar.value = s.get("health", 500)
	enemy_bar.max_value = s.get("enemy_max_health", s.get("max_health", 500))
	enemy_bar.value = s.get("enemy_health", 500)
	player_bar.tooltip_text = "Your base: %d / %d HP" % [player_bar.value, player_bar.max_value]
	enemy_bar.tooltip_text = "Enemy base: %d / %d HP" % [enemy_bar.value, enemy_bar.max_value]
	phase_label.text = {"prep": "PREPARATION", "battle": "BATTLE", "overtime": "SUDDEN DEATH", "ended": "DUEL COMPLETE", "menu": "FRONTLINE: DUEL"}.get(phase, phase.to_upper())
	var seconds: int = int(s.get("elapsed", 0))
	time_label.text = "%02d:%02d  /  %s" % [seconds / 60, seconds % 60, Rules.DIFFICULTIES[clampi(int(s.get("difficulty", 1)),0,2)]]
	if phase == "prep": time_label.text = "%d seconds to prepare" % ceili(float(s.get("prep_remaining", 25)))
	if phase == "overtime": time_label.text += "  /  DOUBLE INCOME"
	phase_label.modulate = Color("ffb0a5") if phase == "overtime" else Color.WHITE
	forces_label.text = "You: %d troops / %d towers     AI: %d troops / %d towers" % [s.get("units", 0), s.get("towers", 0), s.get("ai_units", 0), s.get("ai_towers", 0)]
	speed_button.text = "%dx" % s.get("speed", 1)
	sound_button.text = "Sound on" if s.get("sound", true) else "Sound off"
	skip_button.visible = phase == "prep" and active
	buy_button.visible = building.is_empty()
	cancel_button.visible = not building.is_empty()
	buy_button.text = "Buy Tower - $%d" % Rules.TOWERS[tower_kind].cost
	buy_button.disabled = credits < float(Rules.TOWERS[tower_kind].cost) or not active
	send_button.text = "Send Troop - $%d" % (int(Rules.TROOPS[troop_kind].cost) * count)
	send_button.disabled = credits < float(Rules.TROOPS[troop_kind].cost) * count or not active
	var send_cooldowns: Dictionary = s.get("send_cooldowns", {})
	if float(send_cooldowns.get(troop_kind, 0)) > 0:
		send_button.text = "Ready in %.1fs" % float(send_cooldowns[troop_kind])
		send_button.disabled = true
	amount_picker.select(maxi(0, [1,3,5].find(count)))
	for kind in tower_buttons:
		tower_buttons[kind].add_theme_stylebox_override("normal", _style(Color("484848") if tower_kind == kind else Color("2d2d2d"), Color("bababa") if tower_kind == kind else Color("5a5a5a")))
	for kind in troop_buttons:
		troop_buttons[kind].add_theme_stylebox_override("normal", _style(Color("484848") if troop_kind == kind else Color("2d2d2d"), Color("bababa") if troop_kind == kind else Color("5a5a5a")))
	queue_label.text = "%d troops queued\n%s" % [s.get("queue", 0), "Purchases deploy when battle starts." if phase == "prep" else "Keep pressure on the enemy base."]
	_update_selection(s.get("selected", {}), building, tower_kind, credits)
	var levels: Dictionary = s.get("research", {})
	for kind in research_buttons:
		var level: int = int(levels.get(kind, 0))
		var cost: int = Rules.research_cost(kind, level)
		research_buttons[kind].text = "%s %d/3  $%d" % [str(kind).capitalize(), level, cost] if level < 3 else "%s  MAX" % str(kind).capitalize()
		research_buttons[kind].disabled = level >= 3 or credits < cost or not active
	var cooldowns: Dictionary = s.get("abilities", {})
	for kind in ability_buttons:
		var remaining: float = cooldowns.get(kind, 0)
		var title: String = {"rally": "Q  Rally", "barrage": "W  Barrage", "repair": "E  Repair"}[kind]
		ability_buttons[kind].text = title if remaining <= 0 else "%s  %ds" % [title, ceili(remaining)]
		ability_buttons[kind].disabled = remaining > 0 or phase not in ["battle", "overtime"]

func _update_selection(selected: Dictionary, building: String, tower_kind: String, credits: float) -> void:
	upgrade_button.hide()
	sell_button.hide()
	target_button.hide()
	tip_label.visible = selected.is_empty()
	if not selected.is_empty():
		var kind: String = selected.get("kind", "sentry")
		var level: int = selected.get("level", 1)
		detail_label.text = "%s  /  Level %d  /  %d HP" % [Rules.TOWERS[kind].get("name", kind), level, selected.get("hp", 0)]
		detail_stats.text = "%d kills / %d damage dealt" % [selected.get("kills",0), selected.get("damage_done",0)]
		upgrade_button.show()
		var cost: int = Rules.upgrade_cost(kind, level)
		upgrade_button.text = "Upgrade $%d" % cost if level < 3 else "Maximum level"
		upgrade_button.tooltip_text = "Upgrade this tower [U]."
		upgrade_button.disabled = level >= 3 or credits < cost
		sell_button.show()
		sell_button.text = "Sell +$%d" % int(float(selected.get("invested", Rules.TOWERS[kind].cost)) * 0.7)
		target_button.show()
		target_button.text = "Target: %s" % str(selected.get("target", "First"))
	elif not building.is_empty():
		detail_label.text = "Placing %s" % Rules.TOWERS[building].get("name", building)
		detail_stats.text = "Green = valid / Red = blocked / Left half only"
		tip_label.text = "Click to place. Keep building, or cancel with Esc."
	else:
		var spec: Dictionary = Rules.TOWERS[tower_kind]
		detail_label.text = "%s / $%d" % [spec.get("name", tower_kind), spec.cost]
		detail_stats.text = "HP %d / Damage %d / Range %.1f" % [spec.get("hp",0), spec.get("damage",0), spec.get("range",0)]
		tip_label.text = "Build to defend. Send troops to win."

func show_result(winner: int, stats: Dictionary) -> void:
	pause_layer.hide()
	help_layer.hide()
	if is_instance_valid(result_layer): result_layer.queue_free()
	result_layer = _overlay()
	var panel := _panel(result_layer, Vector2(420, 155), Vector2(600, 590), Color("414141"))
	_label(panel, ["VICTORY", "DEFEAT", "DRAW"][clampi(winner,0,2)], Vector2(36, 32), Vector2(528, 61), 43).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paragraph(panel, ["Your forces won the duel. Your balance of attack and defense prevailed.", "Your opponent won the duel. Try a different balance of troops and towers.", "Neither side could claim the battlefield."][clampi(winner,0,2)], Vector2(45, 119), Vector2(510, 67), 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var duration: int = int(stats.get("elapsed", 0))
	var rows := [["Battle duration", "%02d:%02d" % [duration/60, duration%60]], ["Troops defeated", str(stats.get("kills", 0))], ["Units deployed", str(stats.get("deployed", 0))], ["Local rating", str(stats.get("rating", 1000))]]
	for i in range(rows.size()):
		_label(panel, rows[i][0], Vector2(48, 220+i*39), Vector2(350, 30), 18, MUTED)
		_label(panel, rows[i][1], Vector2(400, 220+i*39), Vector2(150, 30), 21).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button(panel, "Play again", Vector2(55, 423), Vector2(490, 54), func(): action.emit("restart", null), 23)
	_button(panel, "Main menu", Vector2(55, 495), Vector2(490, 44), func(): action.emit("menu", null), 20)

func notify_message(value: String, color: Color = Color.WHITE) -> void:
	toast_serial += 1
	var serial := toast_serial
	toast.text = value
	toast.add_theme_color_override("font_color", color)
	toast.show()
	move_child(toast, get_child_count()-1)
	get_tree().create_timer(3.0).timeout.connect(func():
		if serial == toast_serial: toast.hide()
	)
