extends Control
## Coordinates the duel HUD and forwards actions from its controls.
signal action(command: String, payload: Variant)

const MatchHeader = preload("res://scenes/ui/hud/match_header.gd")
const PurchaseControls = preload("res://scenes/ui/hud/purchase_controls.gd")
const MainMenu = preload("res://scenes/ui/hud/main_menu.gd")
const InspectionPopup = preload("res://scenes/ui/hud/inspection_popup.gd")
const MatchResult = preload("res://scenes/ui/hud/match_result.gd")
const Toast = preload("res://scenes/ui/hud/toast.gd")

@onready var header: MatchHeader = $MatchHeader
@onready var purchase_controls: PurchaseControls = $PurchaseControls
@onready var menu: MainMenu = $MainMenu
@onready var help_overlay: Control = $HelpOverlay
@onready var inspection: InspectionPopup = $InspectionPopup
@onready var result: MatchResult = $MatchResult
@onready var toast: Toast = $Toast

func _ready() -> void:
	header.action.connect(action.emit)
	purchase_controls.action.connect(action.emit)
	menu.action.connect(action.emit)
	result.action.connect(action.emit)
	menu.help_requested.connect(_open_help)


func update_state(state: Dictionary) -> void:
	header.update_state(state)
	purchase_controls.update_state(state)
	menu.update_state(state)


func is_menu_open() -> bool:
	return menu.visible


func is_help_open() -> bool:
	return help_overlay.visible


func show_menu(stats: Dictionary, can_resume: bool = false) -> void:
	inspection.hide()
	help_overlay.hide()
	result.hide()
	toast.hide()
	menu.present(stats, can_resume)


func hide_menu() -> void:
	menu.hide()
	help_overlay.hide()
	result.hide()


func _open_help() -> void:
	help_overlay.show()
	help_overlay.move_to_front()


func show_inspection(info: Dictionary, screen_position: Vector2) -> void:
	if info.is_empty() or is_menu_open() or is_help_open() or result.visible:
		inspection.hide()
		return
	inspection.present(info, screen_position)
	inspection.move_to_front()


func show_result(winner: int, stats: Dictionary) -> void:
	help_overlay.hide()
	inspection.hide()
	result.present(winner, stats)
	result.move_to_front()


func notify_message(value: String, color: Color = Color.WHITE) -> void:
	toast.present(value, color)
	toast.move_to_front()
