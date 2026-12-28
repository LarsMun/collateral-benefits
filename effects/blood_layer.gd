class_name BloodLayer
extends Node3D
## Alle druppels, spatten en voetstappen van een level, in een paar MultiMeshes met
## een vast maximum: de oudste maakt plaats. Gebruik Gore.spray en Gore.trail.

const MAX_DROPS := 160
const MAX_SPLATS := 320
const MAX_WALL := 60
const MAX_PRINTS := 120
const SHAPES := 4
## Wereld en meubels.
const MASK := 1 | 4
const DROPS_PER_SPRAY := 26
## Zoveel druppels samen maken één spoor.
const STAIN_SIZE := 0.09

class Drop:
	var place: Vector3
	var speed: Vector3
	var size: float
	var age: float = 0.0

static var _shapes: Array[Mesh] = []
static var _drop_mesh: Mesh
static var _print_mesh: Mesh

var _drops: Array[Drop] = []
var _air: MultiMesh
var _splats: Array[MultiMesh] = []
## Waar elke vlek en afdruk ligt; INF is weggedweild. Zelf bijgehouden, want
## teruglezen uit een MultiMesh kan niet op elke renderer.
var _places: Dictionary[MultiMesh, PackedVector3Array] = {}
var _splat_count: int = 0
var _prints: MultiMesh
var _print_count: int = 0
## [vlek, muur]; een muur die voor de camera zakt, neemt zijn vlekken mee.
var _on_walls: Array[Array] = []


static func of(node: Node) -> BloodLayer:
	var ground := Gore.ground_of(node)
	for layer: BloodLayer in node.get_tree().get_nodes_in_group("blood_layer"):
		if layer.get_parent() == ground or layer.get_parent().is_ancestor_of(ground):
			return layer
	var result := BloodLayer.new()
	result.name = "BloodLayer"
	result.top_level = true
	result.add_to_group("blood_layer")
	result.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ground.add_child(result)
	return result


func _ready() -> void:
	if _shapes.is_empty():
		for i in SHAPES:
			_shapes.append(_splat_mesh(i))
		_drop_mesh = _make_drop_mesh()
		_print_mesh = _make_print_mesh()
	_air = _add_multimesh(_drop_mesh, MAX_DROPS)
	for mesh in _shapes:
		_splats.append(_add_multimesh(mesh, MAX_SPLATS / SHAPES))
	_prints = _add_multimesh(_print_mesh, MAX_PRINTS, true)
	for shapes: MultiMesh in _splats + ([_prints] as Array[MultiMesh]):
		var places := PackedVector3Array()
		places.resize(shapes.instance_count)
		places.fill(Vector3.INF)
		_places[shapes] = places


func spray(at: Vector3, direction: Vector3, amount: float) -> int:
	var count := clampi(roundi(DROPS_PER_SPRAY * amount * randf_range(0.8, 1.2)), 1, MAX_DROPS)
	var way := direction.normalized() if direction.length() > 0.01 else Vector3.UP
	for i in count:
		var spread := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.28
		drip(at, (way + spread) * randf_range(1.2, 4.6) + Vector3.UP * randf_range(0.2, 1.6),
				randf_range(0.01, 0.022) * (1.6 if randf() < 0.15 else 1.0))
	return count


func drip(at: Vector3, speed: Vector3, size: float) -> void:
	if _drops.size() >= MAX_DROPS:
		_drops.remove_at(0)
	var drop := Drop.new()
	drop.place = at
	drop.speed = speed
	drop.size = size
	_drops.append(drop)


## Zet een vlek op een oppervlak. Op de vloer en op meubels hoort daar een spoor bij.
func splat(at: Vector3, normal: Vector3, radius: float, wall: Node = null) -> void:
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var frame := Basis(side, normal, side.cross(normal)).rotated(normal, randf() * TAU)
	var place := Transform3D(frame.scaled_local(Vector3(radius * randf_range(0.8, 1.5), 1.0, radius)),
			at + normal * randf_range(0.004, 0.012))
	if normal.y > 0.5:
		var index := _splat_count % MAX_SPLATS
		var shape := _splats[index % SHAPES]
		_splat_count += 1
		shape.visible_instance_count = mini(ceili(_splat_count / float(SHAPES)), shape.instance_count)
		shape.set_instance_transform(index / SHAPES, place)
		_places[shape][index / SHAPES] = place.origin
		Stain.leave(self, at, radius if radius > STAIN_SIZE else STAIN_SIZE)
		return
	var visual := MeshInstance3D.new()
	visual.mesh = _shapes.pick_random()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Langgerekt naar beneden: op een muur loopt het uit.
	var down := Vector3.DOWN.slide(normal).normalized()
	if normal.y > -0.5:
		place.basis = Basis(normal.cross(down) * radius, normal, down * radius * randf_range(1.2, 2.6))
	visual.transform = place
	add_child(visual)
	_on_walls.append([visual, _geometry_of(wall)])
	if _on_walls.size() > MAX_WALL:
		(_on_walls[0][0] as Node).queue_free()
		_on_walls.remove_at(0)


## Opgedweild: vlekken op vloer en meubels en voetstappen rond `center` zijn weg.
func wipe(center: Vector3, radius: float) -> void:
	for shapes in _places:
		for i in _places[shapes].size():
			if _places[shapes][i].distance_to(center) <= radius:
				shapes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), _places[shapes][i]))
				_places[shapes][i] = Vector3.INF


## Hoeveel vlekken en afdrukken er rond `center` op de vloer liggen.
func count_near(center: Vector3, radius: float) -> int:
	var result := 0
	for places: PackedVector3Array in _places.values():
		for place in places:
			result += int(place.distance_to(center) <= radius)
	return result


## Voetafdruk; `strength` loopt af van 1 naar 0.
func footprint(at: Vector3, angle: float, left: bool, strength: float) -> void:
	var index := _print_count % MAX_PRINTS
	_print_count += 1
	_prints.visible_instance_count = mini(_print_count, MAX_PRINTS)
	var frame := Basis(Vector3.UP, angle).scaled_local(Vector3(-1.0 if left else 1.0, 1.0, 1.0))
	_places[_prints][index] = at
	_prints.set_instance_transform(index, Transform3D(frame, at + Vector3.UP * randf_range(0.008, 0.014)))
	_prints.set_instance_color(index, Color(Gore.BLOOD, 0.9 * strength))


func splat_count() -> int:
	return mini(_splat_count, MAX_SPLATS) + _on_walls.size()


func print_count() -> int:
	return mini(_print_count, MAX_PRINTS)


func flying_count() -> int:
	return _drops.size()


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() % 15 == 0:
		_follow_walls()
	if _drops.is_empty():
		if _air.visible_instance_count > 0:
			_air.visible_instance_count = 0
		return
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = MASK
	var flying: Array[Drop] = []
	for drop in _drops:
		drop.age += delta
		drop.speed += Vector3.DOWN * 9.8 * delta
		ray.from = drop.place
		ray.to = drop.place + drop.speed * delta
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			drop.place = ray.to
			if drop.age < 2.5:
				flying.append(drop)
		elif hit["collider"] is not RigidBody3D and hit["collider"] is not CharacterBody3D:
			splat(hit["position"], hit["normal"], drop.size * randf_range(2.0, 4.5), hit["collider"])
	_drops = flying
	_air.visible_instance_count = _drops.size()
	for i in _drops.size():
		var drop := _drops[i]
		var along := drop.speed.normalized()
		var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
		var stretch := 1.0 + drop.speed.length() * 0.2
		_air.set_instance_transform(i, Transform3D(Basis(side * drop.size, along * drop.size * stretch,
				side.cross(along) * drop.size), drop.place))


func _follow_walls() -> void:
	var view := get_tree().get_first_node_in_group("room_view") as RoomView
	if view == null or view.cutaway == null:
		return
	for pair in _on_walls:
		var wall: Variant = pair[1]
		if is_instance_valid(wall):
			(pair[0] as Node3D).visible = view.cutaway.cut_of(wall) < 0.3


## Het zichtbare deel dat bij een botsing hoort.
static func _geometry_of(wall: Node) -> GeometryInstance3D:
	if wall == null or wall is GeometryInstance3D:
		return wall as GeometryInstance3D
	if wall.get_parent() is GeometryInstance3D:
		return wall.get_parent()
	for place: Node in [wall, wall.get_parent()]:
		for child in place.get_children():
			if child is GeometryInstance3D:
				return child
	return null


# --- Vormen ---

func _add_multimesh(mesh: Mesh, count: int, has_colors: bool = false) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.use_colors = has_colors
	result.mesh = mesh
	result.instance_count = count
	result.visible_instance_count = 0
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = result
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 15, 200))
	add_child(visual)
	return result


## Spat met straal 1 in het vlak y = 0, met uitlopers.
static func _splat_mesh(index: int) -> Mesh:
	const POINTS := 40
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + index
	# Een golvende rand met een paar ronde uitlopers.
	var lobes: Array[Vector3] = []
	for i in 5:
		lobes.append(Vector3(rng.randf() * TAU, rng.randf_range(0.2, 0.75), rng.randf_range(0.16, 0.3)))
	var rim: PackedVector3Array = []
	for i in POINTS:
		var angle := TAU * i / POINTS
		var reach := 0.72 + 0.08 * sin(angle * 3.0 + index)
		for lobe in lobes:
			reach += lobe.y * exp(-pow(angle_difference(angle, lobe.x) / lobe.z, 2.0))
		rim.append(Vector3(cos(angle), 0, sin(angle)) * reach)
	return _fan(rim, Gore.material_of(Gore.BLOOD))


static func _make_drop_mesh() -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = Gore.material_of(Gore.BLOOD)
	return mesh


## Zool en hak van een rechterschoen, tenen naar -Z.
static func _make_print_mesh() -> Mesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.3
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[Vector3(0, 0, -0.05), Vector2(0.045, 0.085)], [Vector3(-0.005, 0, 0.085), Vector2(0.034, 0.034)]]:
		for i in 14:
			for angle: float in [NAN, TAU * i / 14.0, TAU * (i + 1) / 14.0]:
				tool.set_normal(Vector3.UP)
				tool.set_color(Color.WHITE)
				var out := Vector3.ZERO if is_nan(angle) else Vector3(cos(angle) * part[1].x, 0, sin(angle) * part[1].y)
				tool.add_vertex(part[0] + out)
	tool.set_material(material)
	return tool.commit()


static func _fan(rim: PackedVector3Array, material: Material) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		for vertex: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % rim.size()]]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(vertex)
	tool.set_material(material)
	return tool.commit()
