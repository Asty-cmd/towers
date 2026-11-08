
extends Node3D
class_name Tower

@export var damage: int = 10
@export var attack_range: float = 5.0
@export var attack_speed: float = 1.0
@export var cost: int = 50

var target: Node3D = null

@onready var attack_timer: Timer = $AttackTimer
@onready var attack_range_area: Area3D = $AttackRange


func _ready() -> void:
	attack_timer.wait_time = attack_speed
	attack_timer.start()

	var sphere = attack_range_area.get_node(
        "CollisionShape3D"
	).shape as SphereShape3D

	sphere.radius = attack_range
