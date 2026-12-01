extends Control
## The duel HUD. Buttons send their command through `action` (wired in
## hud.tscn); the panels redraw from the bound HudState.
signal action(command: String, payload: Variant)

const HudState = preload("res://scenes/ui/hud/hud_state.gd")
const MatchHeader = preload("res://scenes/ui/hud/match_header.gd")
const PurchaseControls = preload("res://scenes/ui/hud/purchase_controls.gd")
const MainMenu = preload("res://scenes/ui/hud/main_menu.gd")
const RESULT_TITLES := ["VICTORY", "DEFEAT", "DRAW"]
const RESULT_SUMMARIES := [
	"Your forces won the duel. Your balance of attack and defense prevailed.",
	"Your opponent won the duel. Try a different balance of troops and towers.",
	"Neither side could claim the battlefield.",
]

@onready var header: MatchHeader = $MatchHeader
@onready var purchase_controls: PurchaseControls = $PurchaseControls
@onready var menu: MainMenu = $MainMenu
@onready var help_overlay: Control = $HelpOverlay
@onready var inspection: Panel = $InspectionPopup
@onready var result: Control = $MatchResult
@onready var toast: Label = $Toast

func bind(state: HudState) -> void:
	for panel in [header, purchase_controls, menu]:
		state.changed.connect(panel.refresh.bind(state))

func is_menu_open() -> bool:
	return menu.visible

func is_help_open() -> bool:
	return help_overlay.visible

func show_menu(profile: Dictionary, can_resume: bool = false) -> void:
	inspection.hide()
	help_overlay.hide()
	result.hide()
	toast.hide()
	menu.present(profile, can_resume)

func hide_menu() -> void:
	menu.hide()
	help_overlay.hide()
	result.hide()

func show_inspection(info: Dictionary, screen_position: Vector2) -> void:
	inspection.visible = not info.is_empty() and not is_menu_open() and not is_help_open() and not result.visible
	if not inspection.visible: return
	var title := HudState.title(info)
	if info.entity_type == "tower": title += " · L%d" % info.level
	$InspectionPopup/Details.text = "%s\nHP %.0f / %.0f\nDamage %.1f  ·  Range %.1f" % [title, maxf(0, info.hp), info.max_hp, info.damage, info.range]
	var bounds := get_viewport_rect().size
	inspection.position = Vector2(clampf(screen_position.x + 20, 12, bounds.x - 294), clampf(screen_position.y + 18, 145, minf(560, bounds.y - 120)))

func show_result(winner: int, elapsed: float, kills: int, deployed: int, elo: int) -> void:
	help_overlay.hide()
	inspection.hide()
	$MatchResult/Panel/Title.text = RESULT_TITLES[winner]
	$MatchResult/Panel/Summary.text = RESULT_SUMMARIES[winner]
	$MatchResult/Panel/Duration.text = "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	$MatchResult/Panel/Kills.text = str(kills)
	$MatchResult/Panel/Deployed.text = str(deployed)
	$MatchResult/Panel/Elo.text = str(elo)
	result.show()

func notify_message(value: String, color: Color = Color.WHITE) -> void:
	toast.text = value
	toast.add_theme_color_override("font_color", color)
	toast.show()
	$Toast/DismissTimer.start()

func _on_command(command: String, payload: Variant = null) -> void:
	action.emit(command, payload)

func _on_start() -> void:
	action.emit("start", {"difficulty": menu.difficulty_picker.selected})
