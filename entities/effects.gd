class_name Effects
extends Node3D
## Shots, splash blasts and death puffs, all purely visual (damage is already
## dealt). A pool of MeshInstance3D nodes made from `shot_mesh` and
## `blast_mesh` is reused. Advanced by Match.ticked, so effects freeze with
## pause and follow the game speed.

@export var match_node: Match
@export var shot_mesh: Mesh
@export var blast_mesh: Mesh
@export var pool_size := 100

@export_group("Timing")
@export var shot_time := 0.15
@export var blast_time := 0.25
@export var blast_start_scale := 0.3
@export var blast_end_scale := 3.4
@export var death_end_scale := 1.7

@export_group("Colours")
## Index is the team: [Blue, Red].
@export var team_colors: Array[Color] = [Color("68a6c8"), Color("d97e63")]
@export var splash_color := Color("b8a387")

## Each active effect: {"node", "kind": "shot"|"blast", "from", "to", "end_scale", "time", "duration"}
var _active: Array[Dictionary] = []
var _free_shots: Array[MeshInstance3D] = []
var _free_blasts: Array[MeshInstance3D] = []


func _ready() -> void:
	if match_node:
		bind(match_node)


func bind(_match_node: Match) -> void:
	# TODO: match.unit_fired -> _on_unit_fired, match.unit_died -> _on_unit_died, match.ticked -> advance
	#       pre-make pool_size / 2 of each kind as hidden children (_make(shot_mesh) / _make(blast_mesh))
	pass


func advance(_dt: float) -> void:
	# TODO: for each active effect: time += dt; t = time / duration
	#         shot: node.position = from.lerp(to, t)
	#         blast: node.scale = Vector3.ONE * lerpf(blast_start_scale, end_scale, t)
	#         t >= 1: hide and push back to its free list
	#       Port: game/battle_effects.gd.
	pass


func clear() -> void:
	# TODO: hide every active effect and return it to its free list.
	pass


func _on_unit_fired(_unit: Unit, _target: Unit, _splash: bool) -> void:
	# TODO: shot from unit.weapon.muzzle (or unit) to target, +0.35 up, team_colors[unit.team]
	#       if splash: blast at the target in splash_color, end scale blast_end_scale
	pass


func _on_unit_died(_unit: Unit) -> void:
	# TODO: blast at the unit, team colour darkened, end scale death_end_scale
	pass


func _make(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
