extends Node
## Scene-owned sound effects for orders and combat.

var enabled := true:
	set(value):
		enabled = value
		if not enabled and is_node_ready():
			_stop_players(_cues)
			_stop_players(_attacks)
			_active_cue = null

var _active_cue: AudioStreamPlayer
var _attacks_paused := false

@onready var _cues: Node = $Cues
@onready var _attacks: Node = $Attacks
@onready var _attack_cooldown: Timer = $AttackCooldown

## Play an AudioStreamPlayer by its node name under Cues.
func play(cue: NodePath) -> void:
	if not enabled:
		return
	var player := _cues.get_node_or_null(cue) as AudioStreamPlayer
	if player == null:
		return
	if is_instance_valid(_active_cue):
		_active_cue.stop()
	_active_cue = player
	player.play()


func play_attack(source: String, kind: String) -> bool:
	if not enabled or _attacks_paused or not _attack_cooldown.is_stopped():
		return false
	var player: AudioStreamPlayer
	match source:
		"tower":
			player = $Attacks/Cannon if kind == "cannon" else $Attacks/Tower
		"troop":
			player = $Attacks/Hulk if kind == "hulk" else $Attacks/Troop
		_:
			return false
	# Share the cooldown so busy battles don't drown out other sounds.
	_attack_cooldown.start()
	player.play()
	return true


func set_attacks_paused(value: bool) -> void:
	_attacks_paused = value
	for player: AudioStreamPlayer in _attacks.get_children():
		player.stream_paused = value


func reset_attacks() -> void:
	_stop_players(_attacks)
	_attack_cooldown.stop()
	set_attacks_paused(false)


func _stop_players(group: Node) -> void:
	for player: AudioStreamPlayer in group.get_children():
		player.stop()
