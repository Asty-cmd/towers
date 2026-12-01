extends Control
## Tower and troop orders, the selected tower's details, and research.

const HudState = preload("res://scenes/ui/hud/hud_state.gd")
const Rules = preload("res://game/duel_rules.gd")

@onready var buy_button: Button = $BuyTowerButton
@onready var cancel_button: Button = $CancelTowerButton
@onready var send_button: Button = $SendTroopButton
@onready var tower_buttons: Control = $TowerButtons
@onready var troop_buttons: Control = $TroopButtons
@onready var research_buttons: Control = $Research
@onready var detail_label: Label = $DetailLabel
@onready var detail_stats: Label = $DetailStats
@onready var tip_label: Label = $TipLabel
@onready var upgrade_button: Button = $UpgradeButton
@onready var sell_button: Button = $SellButton
@onready var target_button: Button = $TargetButton
@onready var troop_detail_label: Label = $TroopDetailLabel
@onready var troop_detail_stats: Label = $TroopDetailStats
@onready var troop_description: Label = $TroopDescription

## Button names in hud.tscn are the tower, troop and research kinds.
func _ready() -> void:
	for button: Button in tower_buttons.get_children():
		var spec: Dictionary = Rules.TOWERS[String(button.name)]
		button.text = "%s  $%d" % [spec.name, spec.cost]
		button.tooltip_text = "%s\nHP %d · Damage %d · Range %.1f · Rate %.2fs\nHotkey %d" % [spec.description, spec.hp, spec.damage, spec.range, spec.interval, button.get_index() + 1]
	for button: Button in troop_buttons.get_children():
		var spec: Dictionary = Rules.TROOPS[String(button.name)]
		button.text = "%s  $%d" % [spec.name, spec.cost]
		button.tooltip_text = "%s\nHP %d · Damage %d · Speed %.1f\nOne troop per press · Hotkey %d" % [spec.description, spec.hp, spec.damage, spec.speed, button.get_index() + 5]
	for button: Button in research_buttons.get_children():
		button.tooltip_text = Rules.RESEARCH[String(button.name)].description

func refresh(state: HudState) -> void:
	var active := state.phase in ["prep", "battle"] and not state.paused
	var tower_cost: int = Rules.TOWERS[state.tower_kind].cost
	var troop_spec: Dictionary = Rules.TROOPS[state.troop_kind]
	buy_button.visible = state.building.is_empty()
	cancel_button.visible = not buy_button.visible
	buy_button.text = "Building closed" if state.sudden_death else "Buy Tower - $%d" % tower_cost
	buy_button.disabled = state.sudden_death or state.money < tower_cost or not active
	send_button.text = "Send Troop - $%d" % troop_spec.cost
	send_button.disabled = state.money < troop_spec.cost or not active
	for button: Button in tower_buttons.get_children(): _highlight(button, state.tower_kind)
	for button: Button in troop_buttons.get_children(): _highlight(button, state.troop_kind)
	var army := Rules.army_multiplier(state.research.army)
	troop_detail_label.text = "%s / $%d" % [troop_spec.name, troop_spec.cost]
	troop_detail_stats.text = "HP %.0f / Damage %.1f / Range %.1f" % [troop_spec.hp * army, troop_spec.damage * army, troop_spec.range]
	troop_description.text = troop_spec.description
	for button: Button in research_buttons.get_children():
		var kind := String(button.name)
		var level: int = state.research[kind]
		var cost := Rules.research_cost(kind, level)
		button.text = "%s %d/%d  $%d" % [kind.capitalize(), level, Rules.MAX_LEVEL, cost] if level < Rules.MAX_LEVEL else "%s  MAX" % kind.capitalize()
		button.disabled = level >= Rules.MAX_LEVEL or state.money < cost or not active
	_show_details(state)

func _highlight(button: Button, chosen: String) -> void:
	button.theme_type_variation = &"SelectedButton" if String(button.name) == chosen else &""

func _show_details(state: HudState) -> void:
	var tower := state.selected
	upgrade_button.visible = not tower.is_empty()
	sell_button.visible = upgrade_button.visible
	target_button.visible = upgrade_button.visible
	tip_label.visible = tower.is_empty()
	if not tower.is_empty():
		var level: int = tower.level
		var cost := Rules.upgrade_cost(tower.kind, level)
		detail_label.text = "%s  /  Level %d  /  %d HP" % [tower.name, level, tower.hp]
		detail_stats.text = "Damage %.1f / Range %.1f / %d kills" % [tower.damage, tower.range, tower.kills]
		upgrade_button.text = "Upgrade $%d" % cost if level < Rules.MAX_LEVEL else "Maximum level"
		upgrade_button.disabled = level >= Rules.MAX_LEVEL or state.money < cost or state.paused
		sell_button.text = "Sell +$%d" % Rules.sell_value(tower.invested)
		sell_button.disabled = state.paused
		target_button.text = "Target: %s" % tower.target
		target_button.disabled = state.paused
	elif not state.building.is_empty():
		detail_label.text = "Placing %s" % Rules.TOWERS[state.building].name
		detail_stats.text = "Green = valid / Red = blocked / Left half only"
		tip_label.text = Rules.TOWERS[state.building].description
	elif not state.inspected.is_empty():
		var info := state.inspected
		detail_label.text = "%s / HP %.0f / %.0f" % [HudState.title(info), maxf(0, info.hp), info.max_hp]
		detail_stats.text = "Damage %.1f / Range %.1f" % [info.damage, info.range]
		tip_label.text = "%s %s / inspection only" % [HudState.side_name(info), info.entity_type]
	else:
		var spec: Dictionary = Rules.TOWERS[state.tower_kind]
		detail_label.text = "%s / $%d" % [spec.name, spec.cost]
		detail_stats.text = "HP %d / Damage %d / Range %.1f" % [spec.hp, spec.damage, spec.range]
		tip_label.text = spec.description
