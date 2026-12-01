extends Control
## Match outcome and final stats.
signal action(command: String, payload: Variant)

const HudStyle = preload("res://scenes/ui/hud/hud_style.gd")
const Rules = preload("res://game/duel_rules.gd")

const TITLES := ["VICTORY", "DEFEAT", "DRAW"]
const SUMMARIES := [
	"Your forces won the duel. Your balance of attack and defense prevailed.",
	"Your opponent won the duel. Try a different balance of troops and towers.",
	"Neither side could claim the battlefield.",
]
const STAT_NAMES := ["Battle duration", "Troops defeated", "Units deployed", "ELO"]

var _title: Label
var _summary: Label
var _stat_values: Array[Label] = []

func _ready() -> void:
	HudStyle.add_overlay_shade(self)
	var panel := HudStyle.panel(self, Vector2(420, 155), Vector2(600, 590), Color("414141"))
	_title = HudStyle.label(panel, "", Vector2(36, 32), Vector2(528, 61), 43)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary = HudStyle.paragraph(panel, "", Vector2(45, 119), Vector2(510, 67), 20)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in range(STAT_NAMES.size()):
		var row_y := 220 + i * 39
		HudStyle.label(panel, STAT_NAMES[i], Vector2(48, row_y), Vector2(350, 30), 18, HudStyle.MUTED)
		var value := HudStyle.label(panel, "", Vector2(400, row_y), Vector2(150, 30), 21)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_stat_values.append(value)
	HudStyle.button(panel, "Play again", Vector2(55, 423), Vector2(490, 54), func(): action.emit("restart", null), 23)
	HudStyle.button(panel, "Main menu", Vector2(55, 495), Vector2(490, 44), func(): action.emit("menu", null), 20)


func present(winner: int, stats: Dictionary) -> void:
	var outcome := clampi(winner, 0, TITLES.size() - 1)
	_title.text = TITLES[outcome]
	_summary.text = SUMMARIES[outcome]
	var duration := int(stats.get("elapsed", 0))
	var values := [
		"%02d:%02d" % [duration / 60, duration % 60],
		str(stats.get("kills", 0)),
		str(stats.get("deployed", 0)),
		str(stats.get("elo", stats.get("rating", Rules.STARTING_ELO))),
	]
	for i in range(_stat_values.size()):
		_stat_values[i].text = values[i]
	show()
