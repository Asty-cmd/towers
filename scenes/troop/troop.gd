extends CharacterBody3D

signal reached_base

@export var move_speed: float = 5.0

func _physics_process(delta: float) -> void:
	velocity = Vector3(move_speed, 0, 0)
	move_and_slide()

	for i in range(get_slide_collision_count()):
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		print("I collided with: ", collider.name)

		if collider.name == "EnemyBase":
			reached_base.emit()
			queue_free()
			return
