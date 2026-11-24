class_name App
extends Node
## Composition root: the only place that creates and wires the long-lived
## objects (save store, match, menu). There are no autoloads; everything else
## gets its dependencies through @export or bind(), so any piece can be run
## alone in a test or opened alone in the editor.
##
## Flow: menu -> start_match() -> Match -> match_ended -> result -> menu / play again

@export var match_scene: PackedScene
## Levels offered in the menu, in order. Add a level scene here to make it playable.
@export var levels: Array[PackedScene] = []
@export var rules: GameRules
@export var database_path := "user://frontline.db"
## Off = keep everything in memory (handy while developing; nothing is saved).
@export var use_database := true

@export_group("Nodes")
@export var match_root: Node
@export var menu: MainMenu

var store: SaveStore
var profile := {}
var current_match: Match

var _last_level := 0
var _last_difficulty := 0


func _ready() -> void:
	# TODO: store = SaveStore.new(database_path if use_database else "", rules.starting_elo)
	#       var error := store.open(); if error: push_warning(error)  (store keeps working in memory)
	#       store.import_legacy_json(); profile = store.load_profile()
	#       menu.set_levels(_level_names())
	#       menu.start_requested -> start_match; menu.resume_requested -> _resume
	#       menu.play_again_requested -> start_match(_last_level, _last_difficulty)
	#       menu.show_menu(profile, false)
	pass


## Frees any running match, then instances match_scene with the chosen level
## and difficulty, connects match_ended, and starts it.
func start_match(_level_index: int, _difficulty_index: int) -> void:
	# TODO: if current_match: current_match.queue_free()
	#       current_match = match_scene.instantiate(); set level_scene, difficulty_index, rules
	#       current_match.match_ended.connect(_on_match_ended)
	#       current_match.get_node("Hud").menu_requested -> pause and menu.show_menu(profile, true)
	#       match_root.add_child(current_match); current_match.start(); menu.hide()
	pass


## Updates ELO, saves the profile and the match (with its action history),
## then shows the result.
func _on_match_ended(_winner: int) -> void:
	# TODO: score = Elo.score_for(winner, Team.BLUE); opponent = current_match.difficulty()
	#       elo_after = Elo.after_result(profile.elo, opponent.elo, score, rules.elo_k, rules.min_elo)
	#       record = {"profile_id", "level", "difficulty": opponent.display_name, "opponent": "AI",
	#                 "result": "win"/"loss"/"draw", "elo_before", "elo_after", "duration": current_match.elapsed,
	#                 "seed", "stats": current_match.player(Team.BLUE).stats, "played_at"}
	#       SaveStore.apply_result(profile, score, elo_after); store.save_profile(profile)
	#       store.save_result(record, current_match.history)
	#       menu.show_result(record, store.history(5))
	pass


## Board.display_name of each level, read from the PackedScene's SceneState so
## the levels don't have to be instanced just to fill the menu.
func _level_names() -> PackedStringArray:
	# TODO: for scene in levels: state = scene.get_state(); find property "display_name" on node 0
	return PackedStringArray()
