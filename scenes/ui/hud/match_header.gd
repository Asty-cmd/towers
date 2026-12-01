extends Control
## Economy, base health, match clock and battle toolbar.
signal action(command: String, payload: Variant)

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")
const Rules = preload("res://game/duel_rules.gd")

var player_bar: ProgressBar
var player_hp_label: Label
var enemy_hp_label: Label
var income_label: Label
var phase_label: Label
var time_label: Label
var forces_label: Label
var speed_button: Button
var pause_button: Button
var menu_button: Button
var skip_button: Button

@onready var money_label: Label = $MoneyLabel
@onready var enemy_bar: ProgressBar = $EnemyBaseHealthBar
@onready var enemy_label: Label = $EnemyBaseLabel

func _ready() -> void:
	income_label = HudStyle.label(self, "+$8 / sec", Vector2(26, 64), Vector2(140, 24), 15, HudStyle.MUTED)
	var player_label := HudStyle.label(self, "Your Base", Vector2(188, 20), Vector2(300, 29), 22, HudStyle.BLUE)
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_bar = ProgressBar.new()
	add_child(player_bar)
	HudStyle.place(player_bar, Vector2(188, 56), Vector2(300, 24))
	_skin_bar(player_bar, HudStyle.BLUE)
	player_hp_label = HudStyle.label(self, "500 / 500 HP", Vector2(188, 56), Vector2(300, 24), 14)
	player_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_label.text = "Enemy Base"
	enemy_label.add_theme_font_size_override("font_size", 22)
	enemy_label.add_theme_color_override("font_color", HudStyle.RED)
	enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skin_bar(enemy_bar, HudStyle.RED)
	enemy_hp_label = HudStyle.label(self, "500 / 500 HP", Vector2(952, 56), Vector2(300, 24), 14)
	enemy_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_label = HudStyle.label(self, "PREPARATION", Vector2(520, 20), Vector2(400, 31), 23)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label = HudStyle.label(self, "25 seconds to prepare", Vector2(520, 57), Vector2(400, 25), 16, HudStyle.MUTED)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.label(self, "FRONTLINE: DUEL", Vector2(24, 107), Vector2(260, 24), 15, HudStyle.MUTED)
	forces_label = HudStyle.label(self, "", Vector2(292, 107), Vector2(650, 24), 14, HudStyle.MUTED)
	speed_button = HudStyle.button(self, "1x", Vector2(976, 102), Vector2(55, 32), func(): action.emit("speed", null), 14)
	pause_button = HudStyle.button(self, "Ⅱ", Vector2(1233, 100), Vector2(52, 36), func(): action.emit("pause", null), 25)
	pause_button.tooltip_text = "Pause · P / Space"
	menu_button = HudStyle.button(self, "☰", Vector2(1297, 100), Vector2(54, 36), func(): action.emit("menu", null), 25)
	menu_button.tooltip_text = "Menu"
	skip_button = HudStyle.button(self, "Ready / Skip prep [Space]", Vector2(564, 145), Vector2(312, 36), func(): action.emit("skip", null), 15)

func _skin_bar(bar: ProgressBar, tint: Color) -> void:
	bar.add_theme_stylebox_override("background", HudStyle.style(Color("333333"), Color("626262")))
	bar.add_theme_stylebox_override("fill", HudStyle.style(tint.darkened(0.15), tint.darkened(0.15)))
	bar.add_theme_font_size_override("font_size", 14)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_state(state: Dictionary) -> void:
	var phase: String = state.get("phase", "prep")
	var sudden_death: bool = state.get("sudden_death", false)
	var paused: bool = state.get("paused", false)
	money_label.text = "$%d" % int(state.get("money", 0))
	income_label.text = "+$%s / sec" % str(state.get("income", 8))
	player_bar.max_value = state.get("max_health", 500)
	player_bar.value = state.get("health", 500)
	enemy_bar.max_value = state.get("enemy_max_health", state.get("max_health", 500))
	enemy_bar.value = state.get("enemy_health", 500)
	player_hp_label.text = "%.0f / %.0f HP" % [player_bar.value, player_bar.max_value]
	enemy_hp_label.text = "%.0f / %.0f HP" % [enemy_bar.value, enemy_bar.max_value]
	player_bar.tooltip_text = "Your base: %d / %d HP" % [player_bar.value, player_bar.max_value]
	enemy_bar.tooltip_text = "Enemy base: %d / %d HP" % [enemy_bar.value, enemy_bar.max_value]
	phase_label.text = {"prep": "PREPARATION", "battle": "BATTLE", "ended": "DUEL COMPLETE", "menu": "FRONTLINE: DUEL"}.get(phase, phase.to_upper())
	var seconds: int = int(state.get("elapsed", 0))
	time_label.text = "%02d:%02d  /  %s" % [seconds / 60, seconds % 60, Rules.difficulty_label(int(state.get("difficulty", 0)))]
	if phase == "prep": time_label.text = "%d seconds to prepare" % ceili(float(state.get("prep_remaining", 25)))
	if sudden_death: phase_label.text = "SUDDEN DEATH"
	phase_label.modulate = HudStyle.RED if sudden_death else Color.WHITE
	if paused: phase_label.text = "PAUSED"
	pause_button.text = "▶" if paused else "Ⅱ"
	pause_button.tooltip_text = "Resume · P / Space" if paused else "Pause · P / Space"
	forces_label.text = "You: %d troops / %d towers     AI: %d troops / %d towers" % [state.get("units", 0), state.get("towers", 0), state.get("ai_units", 0), state.get("ai_towers", 0)]
	speed_button.text = "%dx" % state.get("speed", 1)
	skip_button.visible = phase == "prep" and not paused
