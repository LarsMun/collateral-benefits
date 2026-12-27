class_name Gore
extends RefCounted
## Bloed en resten. Alles blijft liggen tot het level opnieuw begint.

const BLOOD := Color(0.36, 0.012, 0.012)
const FLESH := Color(0.5, 0.05, 0.05)

static var _material: StandardMaterial3D


## Plas op de vloer die langzaam groter wordt, met losse druppels eromheen.
static func pool(parent: Node, at: Vector3, radius: float, droplets: int = 14) -> void:
	_blob(parent, at, radius, 1.6)
	for i in droplets:
		var angle := randf() * TAU
		var distance := radius * randf_range(1.0, 2.4)
		var spot := at + Vector3(cos(angle), 0.0, sin(angle)) * distance
		_blob(parent, spot, radius * randf_range(0.05, 0.2), 0.15)


## Brokstukken die rondvliegen en blijven liggen.
static func chunks(parent: Node, at: Vector3, count: int) -> void:
	Debris.burst(parent, at, FLESH, count, true)


static func _blob(parent: Node, at: Vector3, radius: float, grow_time: float) -> void:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = BLOOD
		_material.roughness = 0.15
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Onregelmatige vorm: een waaier van driehoeken met wisselende straal.
	const POINTS := 28
	var phase := randf() * TAU
	var rim: Array[Vector3] = []
	for i in POINTS:
		var angle := TAU * i / POINTS
		var wobble := 1.0 + 0.16 * sin(angle * 3.0 + phase) + 0.1 * sin(angle * 7.0 - phase)
		rim.append(Vector3(cos(angle), 0.0, sin(angle)) * radius * wobble)

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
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
	parent.add_child(visual)
	visual.create_tween().tween_property(visual, "scale", Vector3.ONE, grow_time) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
