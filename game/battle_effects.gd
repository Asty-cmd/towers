extends Node3D
## Bounded visual projectiles. Advance is driven by the match's pause/speed clock.
## The meshes are scenes: scenes/effects/shot_effect.tscn (ball and trail) and
## scenes/effects/burst_effect.tscn (explosions and deaths).
const LIMIT := 100
const ShotScene = preload("res://scenes/effects/shot_effect.tscn")
const BurstScene = preload("res://scenes/effects/burst_effect.tscn")
var effects: Array = []

func consume(event: Dictionary) -> void:
	if effects.size() >= LIMIT:
		return
	var type: String = event.get("type", "")
	var side: int = event.get("side", 0)
	var color := Color("b6c6d4") if side == 0 else Color("d1b4ac")
	var from: Vector3 = event.get("from", event.get("position", Vector3.ZERO))
	var to: Vector3 = event.get("to", event.get("position", from))
	if type in ["shot", "projectile"]:
		var node: Node3D = _add(ShotScene, from + Vector3.UP * 0.35)
		node.get_node("Ball").material_override.albedo_color = color
		var trail: MeshInstance3D = node.get_node("Trail")
		trail.material_override.albedo_color = color.darkened(0.25)
		effects.append({"type": "shot", "node": node, "trail": trail, "from": from + Vector3.UP * 0.35, "to": to + Vector3.UP * 0.35, "ttl": 0.15, "total": 0.15})
	elif type in ["explosion", "death"]:
		var node: MeshInstance3D = _add(BurstScene, to + Vector3.UP * 0.2)
		node.material_override.albedo_color = Color("b8a387") if type == "explosion" else color.darkened(0.25)
		effects.append({"type": type, "node": node, "ttl": 0.25, "total": 0.25})

func advance(delta: float) -> void:
	for effect in effects.duplicate():
		effect.ttl -= delta
		if effect.ttl <= 0:
			effect.node.queue_free()
			effects.erase(effect)
			continue
		var progress: float = 1.0 - effect.ttl / effect.total
		if effect.type == "shot":
			effect.node.position = effect.from.lerp(effect.to, progress)
			var direction: Vector3 = effect.to - effect.from
			if direction.length_squared() > 0.001:
				effect.trail.look_at(effect.to + direction, Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP)
		else:
			effect.node.scale = Vector3.ONE * lerpf(0.3, 3.4 if effect.type == "explosion" else 1.7, progress)

func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	effects.clear()

func _add(scene: PackedScene, at: Vector3) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.position = at
	add_child(node)
	return node
