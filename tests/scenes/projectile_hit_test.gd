extends Node3D
## A shot flies at a red troop and hits it once. Open the scene and press F6
## to watch, or run headless:
##   godot --headless --path . res://tests/scenes/projectile_hit_test.tscn

const ProjectileScene = preload("res://scenes/projectile/projectile.tscn")
const FakeMatch = preload("res://tests/scenes/fake_match.gd")

@onready var target: Node3D = $Target


func _ready() -> void:
	var shot := ProjectileScene.instantiate()
	add_child(shot)
	shot.launch(FakeMatch.new(), {"id": 0, "side": 0}, Vector3(-6, 0.5, 0), target, 12.0, [])
	await get_tree().create_timer(2.0).timeout
	var passed: bool = not is_instance_valid(shot) and target.health.health == 88.0
	print("%s: the projectile hits its target once and is used up" % ("PASS" if passed else "FAIL"))
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if passed else 1)
