class_name AiPlayer
extends Node
## Computer opponent. Every `decision_interval` seconds it rolls 0-99 once and
## submits at most one action to Match, exactly like the human's HUD.
## The RNG is seeded, so the same seed plays the same game.
##
## Roll thresholds (port of game/duel_ai.gd, teammate's weighted version):
##   roll < research_below                        -> buy a random research
##   roll < build_below (build_below_developed
##          once it owns developed_tower_count+)  -> build a random tower (not in sudden death)
##   roll < upgrade_below                         -> upgrade a random own tower
##   roll < send_below                            -> send a random troop
##   otherwise                                    -> wait

@export_enum("Blue", "Red") var team := 1
@export var enabled := true
@export var decision_interval := 1.0

@export_group("Roll thresholds (0-99)")
@export var research_below := 20
@export var build_below := 40
@export var build_below_developed := 30
@export var developed_tower_count := 5
@export var upgrade_below := 50
@export var send_below := 80

var rng := RandomNumberGenerator.new()
## Last decision, shown in the HUD ("Built Cannon", "Waiting"...).
var status := "Waiting"

var _match: Match
var _timer := 0.0


func setup(match_node: Match, seed_value: int) -> void:
	_match = match_node
	rng.seed = seed_value
	_timer = 0.0
	status = "Waiting"


## Called by Match every simulation step (before the prep countdown).
func tick(_dt: float) -> void:
	# TODO: if not enabled or _match.phase == ENDED: return
	#       _timer += dt; while _timer >= decision_interval - 1e-9: _timer -= decision_interval; _decide()
	pass


func _decide() -> void:
	# TODO: roll = rng.randi_range(0, 99); pick by the thresholds above, e.g.
	#       _match.submit({"type": "send", "team": team, "troop": GameRules.id_of(rules.troops[rng.randi() % n])})
	#       set status from the result.
	pass


## Building at the tower limit first sells the tower with the lowest health
## ratio, but only when the new tower is affordable. The cell is random among
## _match.board.buildable_cells(team).
func _try_build(_tower_id: StringName) -> bool:
	# TODO: port game/duel_ai.gd _build.
	return false
