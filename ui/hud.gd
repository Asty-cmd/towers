class_name Hud
extends CanvasLayer
## In-match HUD: top bar, build panel, unit inspection and toast messages, all
## laid out in hud.tscn (colours in ui/theme.tres). A view: it reads Match
## state, shows it, and forwards button presses to the PlayerController. It
## never touches units. Nodes it needs are scene-unique (%Name) in hud.tscn.
##
## Layout containers use mouse_filter = Ignore so clicks on empty screen reach
## the 3D world (PlayerController._unhandled_input). Panels use Stop.

signal menu_requested

@export var match_node: Match
@export var controller: PlayerController
## One per tower, troop and research in rules.tres. Has unique children
## %Name, %Cost, %Hotkey and %Icon.
@export var catalog_button_scene: PackedScene
@export var error_color := Color("db9a95")
@export var toast_time := 3.0

var _tower_group := ButtonGroup.new()
var _troop_group := ButtonGroup.new()

# Top bar
@onready var _money: Label = %Money
@onready var _income: Label = %Income
@onready var _blue_bar: ProgressBar = %BlueBar
@onready var _red_bar: ProgressBar = %RedBar
@onready var _phase: Label = %Phase
@onready var _forces: Label = %Forces
@onready var _ai_status: Label = %AiStatus
@onready var _speed: Button = %Speed
@onready var _pause: Button = %Pause
@onready var _menu: Button = %Menu
# Build panel
@onready var _tower_buttons: Container = %TowerButtons
@onready var _troop_buttons: Container = %TroopButtons
@onready var _research_buttons: Container = %ResearchButtons
@onready var _build: Button = %Build
@onready var _cancel: Button = %Cancel
@onready var _send: Button = %Send
@onready var _details: Label = %Details
# Inspection
@onready var _inspection: Control = %Inspection
@onready var _inspect_title: Label = %InspectTitle
@onready var _inspect_stats: Label = %InspectStats
@onready var _inspect_actions: Control = %InspectActions
@onready var _upgrade: Button = %Upgrade
@onready var _sell: Button = %Sell
@onready var _target: Button = %Target
# Toast
@onready var _toast: Control = %Toast
@onready var _toast_label: Label = %ToastLabel
@onready var _toast_timer: Timer = %ToastTimer


func _ready() -> void:
	_inspection.hide()
	_toast.hide()
	_toast_timer.timeout.connect(_toast.hide)
	_menu.pressed.connect(menu_requested.emit)
	if match_node and controller:
		bind(match_node, controller)


func bind(_match_node: Match, _controller: PlayerController) -> void:
	# TODO: store both, then connect:
	#   _build -> controller.begin_placing; _cancel -> controller.cancel; _send -> controller.request_send
	#   _upgrade / _sell / _target -> controller.request_upgrade / request_sell / request_cycle_target
	#   _speed -> match_node.cycle_speed; _pause -> match_node.toggle_pause
	#   controller.tower_choice_changed / troop_choice_changed -> _show_choice
	#   match_node.action_rejected -> _on_action_rejected
	#   match_node.message -> show_message (only for team == controller.team or Team.NONE)
	#   %RefreshTimer.timeout -> _refresh
	#   build_buttons()
	pass


## Only your own refused actions get a message; the AI's stay quiet.
func _on_action_rejected(action: Dictionary, reason: String) -> void:
	if action.team == controller.team:
		show_message(reason, error_color)


## One button per tower, troop and research in rules.tres, in that order.
## Hotkeys follow the Input Map: towers "1".."4", troops "5".."9", research none.
func build_buttons() -> void:
	# TODO: for each row: free old children; for each entry:
	#   var button := catalog_button_scene.instantiate() as Button; row.add_child(button)
	#   units: proto = rules.prototype(id); button.get_node("%Name").text = proto.display_name,
	#          %Cost "$%d", %Hotkey, %Icon.texture = proto.icon, tooltip_text = proto.description
	#          toggle_mode = true; button_group = _tower_group / _troop_group
	#          pressed -> controller.choose_tower(id) / choose_troop(id)
	#   research: %Name = display_name; pressed -> controller.request_research(id)
	#   set_meta(&"id", id) so _refresh can find the button again
	pass


func show_message(text: String, color := Color("ededed")) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override(&"font_color", color)
	_toast.show()
	_toast_timer.start(toast_time)


## Presses the chosen buttons (keyboard choices must show here too) and fills
## the details line, e.g. "Cannon  HP 260  DMG 34  RNG 4.5  splash".
func _show_choice(_id: StringName) -> void:
	# TODO: set_pressed_no_signal on the matching buttons; port the duel_hud.gd detail text.
	pass


## Ten times a second (%RefreshTimer). Cheap: only label text and disabled flags.
func _refresh() -> void:
	# TODO: port scenes/ui/duel_hud.gd:
	#   _money "$%d"; _income "+$%s / sec"; base bars from board.base_for(team).health
	#   _phase: "%d seconds to prepare" (PREP), "SUDDEN DEATH", "PAUSED", or the clock mm:ss
	#   _forces "You: %d troops / %d towers   AI: %d troops / %d towers"; _ai_status "AI: " + ai.status
	#   _speed "%dx [F]"; _pause "Resume [P]" / "Pause [P]"
	#   buttons: disabled when unaffordable; research shows cost_at(level), disabled at max
	#   _build.disabled = not match_node.is_building_open()
	#   _show_unit(controller.selected if controller.selected else controller.hovered_tower)
	pass


## Stats of the hovered or selected unit; your own selected tower also gets
## Upgrade, Sell and Target buttons.
func _show_unit(_unit: Unit) -> void:
	# TODO: null -> _inspection.hide()
	#   tower: "<Name> Lv %d", HP, damage, range, interval, kills, damage done, targeting.priority_name()
	#   troop: "<Name>", HP, damage, speed (with slow), range
	#   _upgrade "Upgrade $%d [U]" (or "Max level"), _sell "Sell $%d [Delete]", _target "Target: %s"
	#   _inspect_actions.visible = unit == controller.selected and unit.team == controller.team
	pass
