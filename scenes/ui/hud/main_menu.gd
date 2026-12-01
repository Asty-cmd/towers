extends Control
## Main menu, difficulty and ELO previews, and the sound toggle.

const HudState = preload("res://scenes/ui/hud/hud_state.gd")
const Rules = preload("res://game/duel_rules.gd")

@onready var difficulty_picker: OptionButton = $Panel/DifficultyPicker
@onready var elo_preview_label: Label = $Panel/EloPreview
@onready var start_button: Button = $Panel/StartButton
@onready var resume_button: Button = $Panel/ResumeButton
@onready var sound_button: Button = $Panel/SoundButton
@onready var record_label: Label = $Panel/RecordLabel

var _difficulty := 0
var _elo := Rules.STARTING_ELO

func _ready() -> void:
	for index in range(Rules.DIFFICULTIES.size()): difficulty_picker.add_item(Rules.difficulty_label(index))
	difficulty_picker.select(0)
	_update_elo_preview()

func refresh(state: HudState) -> void:
	_difficulty = state.difficulty
	_elo = state.elo
	sound_button.text = "Sound on" if state.sound else "Sound off"
	_update_elo_preview()

func present(profile: Dictionary, can_resume: bool) -> void:
	difficulty_picker.disabled = can_resume
	if can_resume: difficulty_picker.select(_difficulty)
	resume_button.visible = can_resume
	start_button.text = "NEW DUEL" if can_resume else "START DUEL"
	_elo = profile.elo
	record_label.text = "%d wins  /  %d losses    |    ELO %d" % [profile.wins, profile.losses, profile.elo]
	_update_elo_preview()
	show()

func _update_elo_preview() -> void:
	var mode := difficulty_picker.selected
	var win_elo := Rules.elo_after_result(_elo, mode, 1.0)
	var loss_elo := Rules.elo_after_result(_elo, mode, 0.0)
	elo_preview_label.text = "If you win: %d ELO (%+d)\nIf you lose: %d ELO (%+d)" % [win_elo, win_elo - _elo, loss_elo, loss_elo - _elo]
