extends CharacterBody3D

@export var move_speed: float = 2.0

func _physics_process(delta: float) -> void:
	velocity = Vector3(move_speed,0,0)
	move_and_slide()
