class_name MainMenu
extends Control
## Every full-screen panel outside a match, laid out in main_menu.tscn:
##   MainPanel    pick a level and difficulty, ELO preview, record, Start / Resume / Help
##   HelpPanel    how to play (all text is in the scene)
##   ResultPanel  winner, ELO change, match stats, recent matches
## A view: App listens to the signals and starts matches. Profiles and
## records are the Dictionaries SaveStore returns.

signal start_requested(level_index: int, difficulty_index: int)
signal resume_requested
signal play_again_requested

@export var rules: GameRules

var _profile := {}

@onready var _panels: Array[Control] = [%MainPanel, %HelpPanel, %ResultPanel]
@onready var _level: OptionButton = %Level
@onready var _difficulty: OptionButton = %Difficulty
@onready var _elo_preview: Label = %EloPreview
@onready var _record: Label = %Record
@onready var _start: Button = %Start
@onready var _resume: Button = %Resume
@onready var _result_title: Label = %ResultTitle
@onready var _result_elo: Label = %ResultElo
@onready var _result_stats: Label = %ResultStats
@onready var _history: Label = %History


func _ready() -> void:
	_start.pressed.connect(func() -> void: start_requested.emit(_level.selected, _difficulty.selected))
	_resume.pressed.connect(resume_requested.emit)
	%Help.pressed.connect(show_panel.bind(%HelpPanel))
	%HelpBack.pressed.connect(show_panel.bind(%MainPanel))
	%PlayAgain.pressed.connect(play_again_requested.emit)
	%ResultMenu.pressed.connect(show_panel.bind(%MainPanel))
	_difficulty.item_selected.connect(func(_index: int) -> void: _update_elo_preview())


func _unhandled_input(event: InputEvent) -> void:
	if visible and %HelpPanel.visible and event.is_action_pressed(&"cancel"):
		get_viewport().set_input_as_handled()
		show_panel(%MainPanel)


## Shows this menu with only `panel` visible.
func show_panel(panel: Control) -> void:
	for each in _panels:
		each.visible = each == panel
	show()


## App calls this with the display_name of each level scene.
func set_levels(_names: PackedStringArray) -> void:
	# TODO: _level.clear(); _level.add_item(name) for each
	pass


## `profile` is {"elo", "wins", "losses", "draws"}. `in_match` switches Start
## to "NEW DUEL" and shows Resume.
func show_menu(_profile_in: Dictionary, _in_match: bool) -> void:
	# TODO: _profile = profile; fill _difficulty from rules.difficulties (label()) once
	#       _record.text = "%d wins / %d losses | ELO %d" % [...]
	#       _start.text = "NEW DUEL" if in_match else "START DUEL"; _resume.visible = in_match
	#       _update_elo_preview(); show_panel(%MainPanel)
	pass


## `record` is the match row SaveStore saved; `history` is SaveStore.history(5), newest first.
func show_result(_record_in: Dictionary, _history_in: Array[Dictionary]) -> void:
	# TODO: _result_title "VICTORY" / "DEFEAT" / "DRAW" (theme_type_variation BlueLabel / RedLabel)
	#       _result_elo "ELO %d -> %d (%+d)"; _result_stats: duration mm:ss, built, sent, kills, damage
	#       _history: one line per record, "Win vs Veteran  +18"
	#       show_panel(%ResultPanel)
	pass


## "If you win: %d ELO (%+d)\nIf you lose: %d ELO (%+d)" using Elo.after_result
## with the chosen Difficulty.elo as the opponent rating.
func _update_elo_preview() -> void:
	# TODO
	pass
