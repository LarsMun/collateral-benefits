class_name SparkArc
extends RefCounted
## Short, stylised lightning bolt between two points in the world.

const COLOR := Color(0.62, 0.85, 1.0)

static var _material: StandardMaterial3D


static func burst(parent: Node, from: Vector3, to: Vector3, thickness: float = 0.02,
		life: float = 0.09) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, glow())
	var joints := maxi(3, ceili(from.distance_to(to) / 0.09))
	var wobble := from.distance_to(to) * 0.16
	var previous := from
	for i in range(1, joints + 1):
		var next := from.lerp(to, float(i) / joints)
		if i < joints:
			next += Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)) * wobble
		add_rod(mesh, previous, next, thickness)
		previous = next
	mesh.surface_end()

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.top_level = true # points are already in the world
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(visual)
	visual.global_transform = Transform3D.IDENTITY
	var tween := visual.create_tween()
	tween.tween_interval(life)
	tween.tween_callback(visual.queue_free)


## Triangular little rod, within surface_begin and surface_end.
static func add_rod(mesh: ImmediateMesh, from: Vector3, to: Vector3, thickness: float) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in 3:
		var a := side.rotated(along, TAU * i / 3.0) * thickness * 0.5
		var b := side.rotated(along, TAU * (i + 1) / 3.0) * thickness * 0.5
		for vertex: Vector3 in [from + a, to + a, to + b, from + a, to + b, from + b]:
			mesh.surface_add_vertex(vertex)


static func glow() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.albedo_color = Color(1.5, 2.1, 2.6)
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material
