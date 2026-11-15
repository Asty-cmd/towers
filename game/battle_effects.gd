extends Node3D
## Bounded visual projectiles. Advance is driven by the match's pause/speed clock.
const LIMIT := 100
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
		var mesh := SphereMesh.new()
		mesh.radius = 0.11
		mesh.height = 0.22
		mesh.radial_segments = 8
		mesh.rings = 4
		var node := _mesh(mesh, from + Vector3.UP * 0.35, color)
		var trail_mesh := BoxMesh.new()
		trail_mesh.size = Vector3(0.045, 0.045, 0.35)
		var trail := _mesh(trail_mesh, node.position, color.darkened(0.25))
		effects.append({"type": "shot", "node": node, "trail": trail, "from": from + Vector3.UP * 0.35, "to": to + Vector3.UP * 0.35, "ttl": 0.15, "total": 0.15})
	elif type in ["explosion", "death"]:
		var mesh := SphereMesh.new()
		mesh.radius = 0.22
		mesh.height = 0.44
		mesh.radial_segments = 8
		mesh.rings = 4
		var node := _mesh(mesh, to + Vector3.UP * 0.2, Color("b8a387") if type == "explosion" else color.darkened(0.25))
		effects.append({"type": type, "node": node, "ttl": 0.25, "total": 0.25})

func advance(delta: float) -> void:
	for effect in effects.duplicate():
		effect.ttl -= delta
		if effect.ttl <= 0:
			effect.node.queue_free()
			if effect.has("trail"):
				effect.trail.queue_free()
			effects.erase(effect)
			continue
		var progress: float = 1.0 - effect.ttl / effect.total
		if effect.type == "shot":
			effect.node.position = effect.from.lerp(effect.to, progress)
			effect.trail.position = effect.node.position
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

func _mesh(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override = material
	add_child(instance)
	return instance
