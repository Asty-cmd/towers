extends Control
## Main menu, difficulty and ELO previews, and the sound toggle.
signal action(command: String, payload: Variant)
signal help_requested

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")
const Rules = preload("res://game/duel_rules.gd")

var difficulty_picker: OptionButton
var elo_preview_label: Label
var resume_button: Button
var start_button: Button
var sound_button: Button
var record_label: Label

var _match_difficulty := 0
var _preview_elo := Rules.STARTING_ELO

func _ready() -> void:
	HudStyle.add_overlay_shade(self)
	var panel := HudStyle.panel(self, Vector2(340, 155), Vector2(760, 590), Color("414141"))
	HudStyle.label(panel, "FRONTLINE: DUEL", Vector2(40, 26), Vector2(680, 68), 42).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.label(panel, "PLAYER vs AI", Vector2(40, 99), Vector2(680, 30), 20, HudStyle.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.paragraph(panel, "Build towers. Send troops. Destroy the opposing base.\nBoth sides earn money and pay for the same units and defenses.", Vector2(60, 154), Vector2(640, 69), 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.label(panel, "AI difficulty", Vector2(130, 246), Vector2(200, 35), 18, HudStyle.MUTED)
	difficulty_picker = OptionButton.new()
	panel.add_child(difficulty_picker)
	HudStyle.place(difficulty_picker, Vector2(330, 242), Vector2(300, 44))
	for index in range(Rules.DIFFICULTIES.size()): difficulty_picker.add_item(Rules.difficulty_label(index))
	difficulty_picker.select(0)
	HudStyle.skin_button(difficulty_picker, 20)
	difficulty_picker.item_selected.connect(func(_index: int): _update_elo_preview())
	elo_preview_label = HudStyle.label(panel, "", Vector2(60, 292), Vector2(640, 49), 17, HudStyle.MUTED)
	elo_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_elo_preview()
	start_button = HudStyle.button(panel, "START DUEL", Vector2(160, 353), Vector2(440, 45), func(): action.emit("start", {"difficulty": difficulty_picker.selected}), 23)
	resume_button = HudStyle.button(panel, "RESUME DUEL", Vector2(160, 407), Vector2(440, 38), func(): action.emit("resume", null), 20)
	resume_button.hide()
	HudStyle.button(panel, "How to play", Vector2(160, 459), Vector2(211, 40), help_requested.emit, 18)
	sound_button = HudStyle.button(panel, "Sound on", Vector2(389, 459), Vector2(211, 40), func(): action.emit("sound", null), 18)
	record_label = HudStyle.label(panel, "", Vector2(40, 521), Vector2(680, 35), 17, HudStyle.MUTED)
	record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _update_elo_preview() -> void:
	var mode: int = difficulty_picker.selected
	var win_elo: int = Rules.elo_after_result(_preview_elo, mode, 1.0)
	var loss_elo: int = Rules.elo_after_result(_preview_elo, mode, 0.0)
	elo_preview_label.text = "If you win: %d ELO (%+d)\nIf you lose: %d ELO (%+d)" % [win_elo, win_elo - _preview_elo, loss_elo, loss_elo - _preview_elo]


func present(stats: Dictionary, can_resume: bool) -> void:
	difficulty_picker.disabled = can_resume
	if can_resume:
		difficulty_picker.select(clampi(_match_difficulty, 0, Rules.DIFFICULTIES.size() - 1))
	resume_button.visible = can_resume
	start_button.text = "NEW DUEL" if can_resume else "START DUEL"
	_set_preview_elo(stats)
	record_label.text = "%d wins  /  %d losses    |    ELO %d" % [stats.get("wins", 0), stats.get("losses", 0), _preview_elo]
	show()


func update_state(state: Dictionary) -> void:
	_match_difficulty = int(state.get("difficulty", 0))
	_set_preview_elo(state.get("stats", {}))
	sound_button.text = "Sound on" if state.get("sound", true) else "Sound off"


func _set_preview_elo(stats: Dictionary) -> void:
	_preview_elo = maxi(Rules.MIN_ELO, int(stats.get("elo", stats.get("rating", Rules.STARTING_ELO))))
	_update_elo_preview()
