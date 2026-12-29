class_name Gore
extends RefCounted
## Blood and remains. Everything stays until the level restarts. From an
## accident: pool and chunks. From an attack: spray and trail, and those leave a
## suspicious trace (Stain).

const BLOOD := Color(0.36, 0.012, 0.012)
const COFFEE := Color(0.16, 0.07, 0.025)
const FLESH := Color(0.5, 0.05, 0.05)

static var _materials: Dictionary[Color, StandardMaterial3D] = {}


## Puddle on the floor that slowly grows, with loose drops around it.
static func pool(parent: Node, at: Vector3, radius: float, droplets: int = 14,
		color: Color = BLOOD, suspicious: bool = false) -> void:
	_blob(parent, at, radius, 1.6, color)
	if color == BLOOD:
		Stain.leave(parent, at, radius, suspicious)
	for i in droplets:
		var angle := randf() * TAU
		var distance := radius * randf_range(1.0, 2.4)
		var spot := at + Vector3(cos(angle), 0.0, sin(angle)) * distance
		_blob(parent, spot, radius * randf_range(0.05, 0.2), 0.15, color)


## Drops that fly off in an arc and stain floor, furniture and walls.
## `at` is in the world, amount 1 is a good stab. Returns the number of drops.
static func spray(parent: Node, at: Vector3, direction: Vector3, amount: float = 1.0) -> int:
	return BloodLayer.of(parent).spray(at, direction, amount)


## Makes someone walking lose drops, for `seconds`. Calling it again
## makes it worse. Returns the trail; stop() ends it.
static func trail(walker: Node3D, amount: float = 1.0, seconds: float = 25.0) -> BloodTrail:
	var found := walker.get_node_or_null("BloodTrail") as BloodTrail
	if found == null:
		found = BloodTrail.new()
		found.name = "BloodTrail"
		found.amount = 0.0
		walker.add_child(found)
	found.amount = minf(found.amount + amount, 3.0)
	found.seconds = maxf(found.seconds, seconds)
	return found


## Someone mops: all blood on the floor around `center` disappears. Traces (Stain)
## he removes himself.
static func wipe(tree: SceneTree, center: Vector3, radius: float) -> void:
	for pool_: Node3D in tree.get_nodes_in_group("blood_pools"):
		if pool_.global_position.distance_to(center) <= radius:
			pool_.queue_free()
	for layer: BloodLayer in tree.get_nodes_in_group("blood_layer"):
		layer.wipe(center, radius)


## Where something can stay: next to the people, not under someone who walks.
static func ground_of(node: Node) -> Node:
	var result := node
	var step := node
	while step != null and step != node.get_tree().root:
		if step is CharacterLook or step is CharacterBody3D:
			result = step.get_parent()
		step = step.get_parent()
	return result


## Debris that flies around and stays down.
static func chunks(parent: Node, at: Vector3, count: int) -> void:
	Debris.burst(parent, at, FLESH, count, true)


static func material_of(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.15
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[color] = material
	return _materials[color]


static func _blob(parent: Node, at: Vector3, radius: float, grow_time: float,
		color: Color) -> void:
	material_of(color)

	# Irregular shape: a fan of triangles with varying radius.
	const POINTS := 28
	var phase := randf() * TAU
	var rim: Array[Vector3] = []
	for i in POINTS:
		var angle := TAU * i / POINTS
		var wobble := 1.0 + 0.16 * sin(angle * 3.0 + phase) + 0.1 * sin(angle * 7.0 - phase)
		rim.append(Vector3(cos(angle), 0.0, sin(angle)) * radius * wobble)

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _materials[color])
	for i in POINTS:
		for vertex: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % POINTS]]:
			mesh.surface_set_normal(Vector3.UP)
			mesh.surface_add_vertex(vertex)
	mesh.surface_end()

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Small height difference, so overlapping pools do not flicker.
	visual.position = at + Vector3.UP * randf_range(0.012, 0.03)
	visual.scale = Vector3(0.15, 1.0, 0.15)
	if color == BLOOD:
		visual.add_to_group("blood_pools")
	parent.add_child(visual)
	visual.create_tween().tween_property(visual, "scale", Vector3.ONE, grow_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
