class_name Gore
extends RefCounted
## Bloed en resten. Alles blijft liggen tot het level opnieuw begint. Van een
## ongeval: pool en chunks. Van een aanval: spray en trail, en die laten een
## verdacht spoor (Stain) na.

const BLOOD := Color(0.36, 0.012, 0.012)
const COFFEE := Color(0.16, 0.07, 0.025)
const FLESH := Color(0.5, 0.05, 0.05)

static var _materials: Dictionary[Color, StandardMaterial3D] = {}


## Plas op de vloer die langzaam groter wordt, met losse druppels eromheen.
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


## Druppels die in een boog wegvliegen en vlekken maken op vloer, meubels en muren.
## `at` is in de wereld, amount 1 is een flinke steek. Geeft het aantal druppels.
static func spray(parent: Node, at: Vector3, direction: Vector3, amount: float = 1.0) -> int:
	return BloodLayer.of(parent).spray(at, direction, amount)


## Laat een lopend iemand druppels verliezen, `seconds` lang. Nog eens aanroepen
## maakt het erger. Geeft het spoor; met stop() houdt het op.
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


## Iemand dweilt: al het bloed op de vloer rond `center` verdwijnt. Sporen (Stain)
## haalt hij zelf weg.
static func wipe(tree: SceneTree, center: Vector3, radius: float) -> void:
	for pool_: Node3D in tree.get_nodes_in_group("blood_pools"):
		if pool_.global_position.distance_to(center) <= radius:
			pool_.queue_free()
	for layer: BloodLayer in tree.get_nodes_in_group("blood_layer"):
		layer.wipe(center, radius)


## Waar iets kan blijven liggen: naast de mensen, niet onder iemand die loopt.
static func ground_of(node: Node) -> Node:
	var result := node
	var step := node
	while step != null and step != node.get_tree().root:
		if step is CharacterLook or step is CharacterBody3D:
			result = step.get_parent()
		step = step.get_parent()
	return result


## Brokstukken die rondvliegen en blijven liggen.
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

	# Onregelmatige vorm: een waaier van driehoeken met wisselende straal.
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
	# Klein hoogteverschil, zodat overlappende plassen niet flikkeren.
	visual.position = at + Vector3.UP * randf_range(0.012, 0.03)
	visual.scale = Vector3(0.15, 1.0, 0.15)
	if color == BLOOD:
		visual.add_to_group("blood_pools")
	parent.add_child(visual)
	visual.create_tween().tween_property(visual, "scale", Vector3.ONE, grow_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
