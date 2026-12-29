class_name Reach
extends RefCounted
## Is there a wall in between? Walls are recognised by the group "nav_static"; over a
## desk you can just look and work.

const WORLD_LAYER := 1
const HEIGHT := 0.6
## Something on or just in a wall (socket, lift button) does not count as behind it.
const WALL_SLACK := 0.2


static func is_blocked(from: Node3D, target: Vector3) -> bool:
	var start := from.global_position + Vector3.UP * HEIGHT
	var end := Vector3(target.x, start.y, target.z)
	var query := PhysicsRayQueryParameters3D.create(start, end, WORLD_LAYER)
	var skipped: Array[RID] = []
	while true:
		query.exclude = skipped
		var hit := from.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or end.distance_to(hit.position) < WALL_SLACK:
			return false
		if _is_wall(hit.collider):
			return true
		skipped.append(hit.rid)
	return false


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _is_wall(node: Node) -> bool:
	while node != null:
		if node.is_in_group("nav_static"):
			return true
		node = node.get_parent()
	return false
