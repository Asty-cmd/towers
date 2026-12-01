extends Control
## Tower and troop orders, the selected unit's details, and research upgrades.
signal action(command: String, payload: Variant)

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")
const Rules = preload("res://game/duel_rules.gd")
const TOWER_KINDS := ["sentry", "cannon", "frost", "sniper"]
const TROOP_KINDS := ["soldier", "runner", "hulk", "sapper", "ranger"]


var tower_buttons: Dictionary = {}
var troop_buttons: Dictionary = {}
var research_buttons: Dictionary = {}
var detail_label: Label
var detail_stats: Label
var tip_label: Label
var upgrade_button: Button
var sell_button: Button
var target_button: Button
var troop_detail_label: Label
var troop_detail_stats: Label
var troop_description: Label

@onready var buy_button: Button = $BuyTowerButton
@onready var send_button: Button = $SendTroopButton
@onready var cancel_button: Button = $CancelTowerButton

func _ready() -> void:
	for button: Button in [buy_button, send_button, cancel_button]:
		HudStyle.skin_button(button, 22)
	buy_button.pressed.connect(func(): action.emit("buy", null))
	send_button.pressed.connect(func(): action.emit("send", null))
	cancel_button.pressed.connect(func(): action.emit("cancel", null))
	cancel_button.hide()
	var panel := HudStyle.panel(self, Vector2(10, 682), Vector2(1420, 208))
	# Existing controls stay at the same visual prominence as in the prototype.
	move_child(panel, 0)
	HudStyle.label(self, "TOWERS  /  build on your side", Vector2(26, 686), Vector2(530, 23), 13, HudStyle.MUTED)
	HudStyle.label(self, "TROOPS  /  send toward the enemy base", Vector2(758, 686), Vector2(630, 23), 13, HudStyle.MUTED)
	for i in range(TOWER_KINDS.size()):
		var kind: String = TOWER_KINDS[i]
		var spec: Dictionary = Rules.TOWERS[kind]
		var button := HudStyle.button(self, "%s  $%d" % [spec.get("name", kind), spec.cost], Vector2(24 + i*139, 711), Vector2(131, 31), func(): action.emit("tower_kind", kind), 14)
		button.tooltip_text = "%s\nHP %d · Damage %d · Range %.1f · Rate %.2fs\nHotkey %d" % [spec.get("description", ""), spec.get("hp", 0), spec.get("damage", 0), spec.get("range", 0), spec.get("interval", 0), i+1]
		tower_buttons[kind] = button
	for i in range(TROOP_KINDS.size()):
		var kind: String = TROOP_KINDS[i]
		var spec: Dictionary = Rules.TROOPS[kind]
		var button := HudStyle.button(self, "%s  $%d" % [spec.get("name", kind), spec.cost], Vector2(756 + i*129, 711), Vector2(121, 31), func(): action.emit("troop_kind", kind), 14)
		button.tooltip_text = "%s\nHP %d · Damage %d · Speed %.1f\nOne troop per press · Hotkey %d" % [spec.get("description", ""), spec.get("hp", 0), spec.get("damage", 0), spec.get("speed", 0), i+5]
		troop_buttons[kind] = button
	detail_label = HudStyle.label(self, "Sentry / $50", Vector2(26, 751), Vector2(365, 25), 19)
	detail_stats = HudStyle.label(self, "Place on an empty tile in your half.", Vector2(26, 780), Vector2(365, 23), 13, HudStyle.MUTED)
	troop_detail_label = HudStyle.label(self, "Troop / $10", Vector2(1050, 750), Vector2(350, 25), 19)
	troop_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	troop_detail_stats = HudStyle.label(self, "HP 35 / Damage 7", Vector2(1050, 780), Vector2(350, 23), 13, HudStyle.MUTED)
	troop_detail_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	troop_description = HudStyle.paragraph(self, "", Vector2(1050, 807), Vector2(350, 36), 13, HudStyle.MUTED)
	troop_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	upgrade_button = HudStyle.button(self, "Upgrade [U]", Vector2(26, 810), Vector2(137, 29), func(): action.emit("upgrade", null), 13)
	sell_button = HudStyle.button(self, "Sell [Del]", Vector2(171, 810), Vector2(105, 29), func(): action.emit("sell", null), 13)
	target_button = HudStyle.button(self, "Target: First", Vector2(284, 810), Vector2(179, 29), func(): action.emit("target", null), 13)
	tip_label = HudStyle.paragraph(self, Rules.TOWERS.sentry.description, Vector2(26, 807), Vector2(650, 36), 14, HudStyle.MUTED)
	for i in range(3):
		var kind: String = ["economy", "army", "fortify"][i]
		var button := HudStyle.button(self, kind.capitalize(), Vector2(426.5 + i*199, 848), Vector2(189, 29), func(): action.emit("research", kind), 13)
		button.tooltip_text = Rules.RESEARCH[kind].description
		research_buttons[kind] = button
	HudStyle.label(self, "B  Buy tower     T  Send troop     1-4  Tower type     5-9  Troop type     Right click / Esc  Cancel     F  Speed", Vector2(24, 880), Vector2(1392, 18), 11, HudStyle.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func update_state(state: Dictionary) -> void:
	var phase: String = state.get("phase", "prep")
	var active: bool = phase in ["prep", "battle"] and not state.get("paused", false)
	var sudden_death: bool = state.get("sudden_death", false)
	var credits: float = state.get("money", 0)
	var tower_kind: String = state.get("tower_kind", "sentry")
	var troop_kind: String = state.get("troop_kind", "soldier")
	var building: String = state.get("building", "")
	buy_button.visible = building.is_empty()
	cancel_button.visible = not building.is_empty()
	buy_button.text = "Building closed" if sudden_death else "Buy Tower - $%d" % Rules.TOWERS[tower_kind].cost
	buy_button.disabled = sudden_death or credits < float(Rules.TOWERS[tower_kind].cost) or not active
	send_button.text = "Send Troop - $%d" % (int(Rules.TROOPS[troop_kind].cost))
	send_button.disabled = credits < float(Rules.TROOPS[troop_kind].cost) or not active
	for kind in tower_buttons:
		tower_buttons[kind].add_theme_stylebox_override("normal", HudStyle.style(Color("484848") if tower_kind == kind else Color("2d2d2d"), Color("bababa") if tower_kind == kind else Color("5a5a5a")))
	for kind in troop_buttons:
		troop_buttons[kind].add_theme_stylebox_override("normal", HudStyle.style(Color("484848") if troop_kind == kind else Color("2d2d2d"), Color("bababa") if troop_kind == kind else Color("5a5a5a")))
	var troop_spec: Dictionary = Rules.TROOPS[troop_kind]
	var army_level: int = int(state.get("research", {}).get("army", 0))
	var army_multiplier: float = 1.0 + army_level * 0.15
	troop_detail_label.text = "%s / $%d" % [troop_spec.name, troop_spec.cost]
	troop_detail_stats.text = "HP %.0f / Damage %.1f / Range %.1f" % [troop_spec.hp * army_multiplier, troop_spec.damage * army_multiplier, troop_spec.range]
	troop_description.text = troop_spec.description
	_update_selection(state, building, tower_kind, credits)
	var levels: Dictionary = state.get("research", {})
	for kind in research_buttons:
		var level: int = int(levels.get(kind, 0))
		var cost: int = Rules.research_cost(kind, level)
		research_buttons[kind].text = "%s %d/3  $%d" % [str(kind).capitalize(), level, cost] if level < 3 else "%s  MAX" % str(kind).capitalize()
		research_buttons[kind].disabled = level >= 3 or credits < cost or not active

func _update_selection(state: Dictionary, building: String, tower_kind: String, credits: float) -> void:
	var selected: Dictionary = state.get("selected", {})
	upgrade_button.hide()
	sell_button.hide()
	target_button.hide()
	tip_label.visible = selected.is_empty()
	if not selected.is_empty():
		var kind: String = selected.get("kind", "sentry")
		var level: int = selected.get("level", 1)
		detail_label.text = "%s  /  Level %d  /  %d HP" % [Rules.TOWERS[kind].get("name", kind), level, selected.get("hp", 0)]
		var stats: Dictionary = Rules.tower_stats(kind, level)
		var damage: float = selected.get("damage", stats.damage * (1.0 + int(state.get("research", {}).get("fortify", 0)) * 0.1))
		detail_stats.text = "Damage %.1f / Range %.1f / %d kills" % [damage, stats.range, selected.get("kills", 0)]
		upgrade_button.show()
		var cost: int = Rules.upgrade_cost(kind, level)
		upgrade_button.text = "Upgrade $%d" % cost if level < 3 else "Maximum level"
		upgrade_button.tooltip_text = "Upgrade this tower [U]."
		upgrade_button.disabled = level >= 3 or credits < cost or state.get("paused", false)
		sell_button.show()
		sell_button.disabled = state.get("paused", false)
		sell_button.text = "Sell +$%d" % int(float(selected.get("invested", Rules.TOWERS[kind].cost)) * 0.7)
		target_button.show()
		target_button.disabled = state.get("paused", false)
		target_button.text = "Target: %s" % str(selected.get("target", "First"))
	elif not building.is_empty():
		detail_label.text = "Placing %s" % Rules.TOWERS[building].get("name", building)
		detail_stats.text = "Green = valid / Red = blocked / Left half only"
		tip_label.text = Rules.TOWERS[building].description
	elif not state.get("inspected", {}).is_empty():
		var inspected: Dictionary = state.inspected
		var is_tower: bool = inspected.get("entity_type", "troop") == "tower"
		var kind: String = inspected.get("kind", "soldier")
		var spec: Dictionary = Rules.TOWERS.get(kind, {}) if is_tower else Rules.TROOPS.get(kind, {})
		var owner: String = "Enemy" if int(inspected.get("side", 0)) == 1 else "Friendly"
		detail_label.text = "%s %s / HP %.0f / %.0f" % [owner, spec.get("name", kind), maxf(0, inspected.get("hp", 0)), inspected.get("max_hp", 0)]
		detail_stats.text = "Damage %.1f / Range %.1f" % [inspected.get("damage", spec.get("damage", 0)), inspected.get("range", spec.get("range", 0))]
		tip_label.text = "%s %s / inspection only" % [owner, "tower" if is_tower else "troop"]
	else:
		var spec: Dictionary = Rules.TOWERS[tower_kind]
		detail_label.text = "%s / $%d" % [spec.get("name", tower_kind), spec.cost]
		detail_stats.text = "HP %d / Damage %d / Range %.1f" % [spec.get("hp",0), spec.get("damage",0), spec.get("range",0)]
		tip_label.text = spec.description
