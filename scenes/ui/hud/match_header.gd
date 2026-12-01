extends Control
## Economy, base health, match clock and battle toolbar.

const HudState = preload("res://scenes/ui/hud/hud_state.gd")
const Rules = preload("res://game/duel_rules.gd")
const PHASE_TITLES := {"prep": "PREPARATION", "battle": "BATTLE", "ended": "DUEL COMPLETE"}

@onready var money_label: Label = $MoneyLabel
@onready var income_label: Label = $IncomeLabel
@onready var player_bar: ProgressBar = $PlayerBaseHealthBar
@onready var player_hp_label: Label = $PlayerHpLabel
@onready var enemy_bar: ProgressBar = $EnemyBaseHealthBar
@onready var enemy_hp_label: Label = $EnemyHpLabel
@onready var phase_label: Label = $PhaseLabel
@onready var time_label: Label = $TimeLabel
@onready var forces_label: Label = $ForcesLabel
@onready var speed_button: Button = $SpeedButton
@onready var pause_button: Button = $PauseButton
@onready var menu_button: Button = $MenuButton
@onready var skip_button: Button = $SkipButton

func refresh(state: HudState) -> void:
	money_label.text = "$%d" % state.money
	income_label.text = "+$%s / sec" % str(state.income)
	player_bar.max_value = state.max_health
	player_bar.value = state.health
	enemy_bar.max_value = state.enemy_max_health
	enemy_bar.value = state.enemy_health
	player_hp_label.text = "%.0f / %.0f HP" % [state.health, state.max_health]
	enemy_hp_label.text = "%.0f / %.0f HP" % [state.enemy_health, state.enemy_max_health]
	phase_label.text = PHASE_TITLES[state.phase]
	if state.sudden_death: phase_label.text = "SUDDEN DEATH"
	if state.paused: phase_label.text = "PAUSED"
	phase_label.theme_type_variation = &"RedLabel" if state.sudden_death else &""
	var seconds := int(state.elapsed)
	time_label.text = "%d seconds to prepare" % ceili(state.prep_remaining) if state.phase == "prep" else "%02d:%02d  /  %s" % [seconds / 60, seconds % 60, Rules.difficulty_label(state.difficulty)]
	pause_button.text = "▶" if state.paused else "Ⅱ"
	pause_button.tooltip_text = ("Resume" if state.paused else "Pause") + " · P / Space"
	forces_label.text = "You: %d troops / %d towers     AI: %d troops / %d towers" % [state.units, state.towers, state.ai_units, state.ai_towers]
	speed_button.text = "%dx" % state.speed
	skip_button.visible = state.phase == "prep" and not state.paused
