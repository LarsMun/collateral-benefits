class_name AccessoryBuilder
extends RefCounted
## Bouwt accessoires uit eenvoudige vormen. Alles staat in de rusthouding
## (T-pose, zie PoseRig) op zijn plek; CharacterLook hangt het aan het bot.
## Maten komen uit de meshes zelf, zodat het op elk model past.

const STEEL := Color("4c4f52")
const DARK := Color("1d1e20")
const PAPER := Color("bdbbb0")
const GOLD := Color("9c8240")
const CORD := Color("3d5f78")

static var _cache: Dictionary = {}

var _tools: Dictionary = {}


## Onderdelen voor dit uiterlijk: [{"bone", "mesh", "id"}].
static func for_look(look: Appearance) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var head := look.head
	if look.has_glasses:
		result.append(_item(look, "Head", &"glasses", head))
	if look.has_headset:
		result.append(_item(look, "Head", &"headset", head))
	if look.has_lanyard:
		result.append(_item(look, "Chest", &"lanyard", look.top))
	if look.has_guard_gear:
		result.append(_item(look, "Head", &"cap", head))
		result.append(_item(look, "Chest", &"badge", look.top))
	if look.has_clipboard:
		result.append(_item(look, "Wrist.L", &"clipboard", &""))
		result.append(_item(look, "Wrist.R", &"pencil", &""))
	return result


static func mug(look: Appearance) -> Dictionary:
	return _item(look, "Wrist.R", &"mug", &"")


static func _item(look: Appearance, bone: String, id: StringName, variant: StringName) -> Dictionary:
	var key := "%s|%s|%s" % [look.model, id, variant]
	if not _cache.has(key):
		var builder := AccessoryBuilder.new()
		builder.call("_build_" + id, look)
		_cache[key] = builder._finish()
	return {"bone": bone, "id": id, "mesh": _cache[key]}


func _build_glasses(look: Appearance) -> void:
	var eyes := _eyes(look)
	var x := eyes.size.x * 0.5 * 0.62
	var y := eyes.get_center().y
	var z := eyes.position.z - 0.012
	var half := Vector2(0.027, 0.021)
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * x, y, z)
		for end: float in [-1.0, 1.0]:
			_box(Vector3(half.x * 2.0 + 0.008, 0.008, 0.008), c + Vector3(0, half.y * end, 0), DARK)
			_box(Vector3(0.008, half.y * 2.0, 0.008), c + Vector3(half.x * end, 0, 0), DARK)
		_rod(c + Vector3(side * half.x, 0.006, 0), Vector3(side * 0.078, y + 0.004, z + 0.10), 0.0045, DARK)
	_box(Vector3(maxf(2.0 * (x - half.x), 0.006), 0.007, 0.007), Vector3(0, y + 0.006, z), DARK)


func _build_headset(look: Appearance) -> void:
	var skull := _bounds(look, "heads", look.head)
	var eyes := _eyes(look)
	var ear := Vector3(0.088, eyes.get_center().y - 0.015, eyes.position.z + 0.10)
	var top := skull.end.y + 0.004
	var previous := Vector3.ZERO
	for i in 9:
		var angle := PI * i / 8.0
		var point := Vector3(cos(angle) * (ear.x + 0.008), ear.y + sin(angle) * (top - ear.y), ear.z)
		if i > 0:
			_rod(previous, point, 0.009, STEEL)
		previous = point
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * (ear.x - 0.012), ear.y, ear.z), Vector3(side * (ear.x + 0.018), ear.y, ear.z), 0.032, DARK)
	var mouth := Vector3(-0.045, ear.y - 0.075, eyes.position.z - 0.02)
	_rod(Vector3(-ear.x - 0.008, ear.y - 0.02, ear.z), mouth, 0.005, STEEL)
	_box(Vector3(0.022, 0.016, 0.016), mouth, DARK)


func _build_lanyard(look: Appearance) -> void:
	var low := 1.10 * _size(look)
	var high := 1.455 * _size(look)
	for side: float in [-1.0, 1.0]:
		var points: PackedVector3Array = []
		for i in 9:
			var t := i / 8.0
			points.append(_on_body(look, side * 0.075 * (1.0 - t), lerpf(high, low, t), 0.007))
		_strip(points, 0.016, CORD)
	var card := _on_body(look, 0.0, low - 0.05, 0.02)
	_box(Vector3(0.075, 0.10, 0.008), card, PAPER)
	_box(Vector3(0.075, 0.024, 0.010), card + Vector3(0, 0.032, 0), CORD)
	_box(Vector3(0.026, 0.032, 0.011), card + Vector3(-0.014, -0.012, 0), STEEL)


func _build_cap(look: Appearance) -> void:
	var skull := _bounds(look, "heads", look.head)
	var eyes := _eyes(look)
	var width := maxf(skull.size.x, 0.17) * 0.5 + 0.002
	var depth := (skull.end.z - eyes.position.z) * 0.5 + 0.006
	var center := Vector3(0, eyes.end.y + 0.045, eyes.position.z + depth - 0.012)
	var navy := Color("1f2937")
	# Band, bol en klep.
	var band := CylinderMesh.new()
	band.top_radius = 1.0
	band.bottom_radius = 1.0
	band.height = 0.05
	band.radial_segments = 14
	band.rings = 1
	_add(band, Transform3D(Basis.from_scale(Vector3(width, 1, depth)), center + Vector3(0, 0.02, 0)), DARK)
	var crown := CylinderMesh.new()
	crown.top_radius = 1.05
	crown.bottom_radius = 1.0
	crown.height = maxf(skull.end.y - center.y - 0.02, 0.055)
	crown.radial_segments = 14
	crown.rings = 1
	var tilt := Basis(Vector3.RIGHT, 0.10) * Basis.from_scale(Vector3(width, 1, depth))
	_add(crown, Transform3D(tilt, center + Vector3(0, 0.045 + crown.height * 0.5, 0)), navy)
	var peak := CylinderMesh.new()
	peak.top_radius = 0.95
	peak.bottom_radius = 1.0
	peak.height = 0.010
	peak.radial_segments = 14
	peak.rings = 1
	var slope := Basis(Vector3.RIGHT, -0.25) * Basis.from_scale(Vector3(width * 0.92, 1, depth * 0.62))
	_add(peak, Transform3D(slope, center + Vector3(0, -0.004, -depth * 0.72)), DARK)
	_box(Vector3(0.034, 0.034, 0.012), center + Vector3(0, 0.062, -depth * 1.06), GOLD)


func _build_badge(look: Appearance) -> void:
	var s := _size(look)
	var star := _on_body(look, -0.075, 1.27 * s, 0.006)
	_box(Vector3(0.042, 0.05, 0.012), star, GOLD)
	# Portofoon op de borst, met antenne.
	var radio := _on_body(look, 0.085, 1.26 * s, 0.014)
	_box(Vector3(0.046, 0.085, 0.03), radio, DARK)
	_rod(radio + Vector3(0.014, 0.04, 0), radio + Vector3(0.014, 0.11, 0), 0.005, DARK)
	# Wie geen stropdas in het model heeft, krijgt er hier een.
	if not CharacterParts.entry(look.model, "tops", look.top).get("tie", false):
		var points: PackedVector3Array = []
		for i in 8:
			points.append(_on_body(look, 0.0, lerpf(1.40, 1.10, i / 7.0) * s, 0.008))
		_strip(points, 0.045, look.tie_color)


func _build_mug(look: Appearance) -> void:
	# In rust kijkt de duim naar -Z: dat is de bovenkant van de mok.
	var center := _palm(look, "R") + Vector3(0, -0.042, -0.005)
	var up := Vector3.FORWARD
	_rod(center - up * 0.05, center + up * 0.05, 0.042, PAPER)
	_rod(center + up * 0.050, center + up * 0.0515, 0.036, Color("2a1c12"))
	_box(Vector3(0.012, 0.03, 0.012), center + Vector3(0, -0.054, -0.028), PAPER)
	_box(Vector3(0.012, 0.03, 0.012), center + Vector3(0, -0.054, 0.028), PAPER)
	_box(Vector3(0.012, 0.012, 0.068), center + Vector3(0, -0.070, 0), PAPER)


func _build_clipboard(look: Appearance) -> void:
	# Ligt op handpalm en onderarm, lange kant met de vingers mee.
	var center := _palm(look, "L") + Vector3(0.02, -0.032, 0.0)
	_box(Vector3(0.33, 0.010, 0.235), center, Color("5b4028"))
	_box(Vector3(0.29, 0.006, 0.205), center + Vector3(0.008, -0.007, 0), PAPER)
	_box(Vector3(0.035, 0.020, 0.10), center + Vector3(-0.145, -0.010, 0), STEEL)
	for i in 5:
		_box(Vector3(0.007, 0.002, 0.15), center + Vector3(-0.08 + i * 0.04, -0.011, 0), STEEL)


func _build_pencil(look: Appearance) -> void:
	var grip := _palm(look, "R") + Vector3(0.03, -0.045, -0.02)
	var along := Vector3(0.35, -0.75, -0.55).normalized()
	_rod(grip - along * 0.10, grip + along * 0.065, 0.007, Color("a5832f"))
	_rod(grip + along * 0.065, grip + along * 0.085, 0.004, DARK)


## Midden van de handpalm in rusthouding.
static func _palm(look: Appearance, side: String) -> Vector3:
	var skeleton := CharacterParts.skeleton_of(look.model)
	var place := CharacterParts.placement(look.model)
	var knuckle := (place * skeleton.get_bone_global_rest(skeleton.find_bone("Middle2." + side))).origin
	var wrist := (place * skeleton.get_bone_global_rest(skeleton.find_bone("Wrist." + side))).origin
	return wrist.lerp(knuckle, 0.8)


## Schaal ten opzichte van de maten waarop de romp is ingemeten.
static func _size(look: Appearance) -> float:
	return CharacterParts.MODELS[look.model]["height"] / 1.78


static func _faces(look: Appearance, group: String, id: StringName) -> PackedVector3Array:
	var mesh := CharacterParts.mesh_of(look.model, CharacterParts.entry(look.model, group, id))
	return CharacterParts.placement(look.model) * mesh.get_faces()


static func _bounds(look: Appearance, group: String, id: StringName) -> AABB:
	return _enclose(_faces(look, group, id))


static func _eyes(look: Appearance) -> AABB:
	var mesh := CharacterParts.mesh_of(look.model, CharacterParts.entry(look.model, "heads", look.head))
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name == CharacterParts.MODELS[look.model]["eyes"]:
			var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			return _enclose(CharacterParts.placement(look.model) * points)
	return AABB()


static func _enclose(points: PackedVector3Array) -> AABB:
	var result := AABB(points[0], Vector3.ZERO)
	for point in points:
		result = result.expand(point)
	return result


## Punt op de voorkant van de romp, `gap` meter ervoor.
static func _on_body(look: Appearance, x: float, y: float, gap: float) -> Vector3:
	var hit := _body(look).intersect_ray(Vector3(x, y, -1.0), Vector3.BACK)
	if hit.is_empty():
		return Vector3(x, y, -0.10 - gap)
	return hit["position"] + Vector3.FORWARD * gap


static func _body(look: Appearance) -> TriangleMesh:
	var key := "body|%s|%s" % [look.model, look.top]
	if not _cache.has(key):
		var shape := TriangleMesh.new()
		shape.create_from_faces(_faces(look, "tops", look.top))
		_cache[key] = shape
	return _cache[key]


func _box(size: Vector3, center: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, Transform3D(Basis.IDENTITY, center), color)


func _rod(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 6 if radius < 0.02 else 10
	mesh.rings = 1
	var turn := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	_add(mesh, Transform3D(turn, (from + to) / 2.0), color)


## Plat lint langs punten, met de voorkant naar -Z.
func _strip(points: PackedVector3Array, width: float, color: Color) -> void:
	for i in points.size() - 1:
		var along := points[i + 1] - points[i]
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, along.length() + 0.004, 0.005)
		_add(mesh, Transform3D(Basis(Quaternion(Vector3.DOWN, along.normalized())), (points[i] + points[i + 1]) / 2.0), color)


func _add(mesh: PrimitiveMesh, place: Transform3D, color: Color) -> void:
	if not _tools.has(color):
		_tools[color] = SurfaceTool.new()
	(_tools[color] as SurfaceTool).append_from(mesh, 0, place)


func _finish() -> ArrayMesh:
	var result := ArrayMesh.new()
	for color: Color in _tools:
		(_tools[color] as SurfaceTool).commit(result)
		result.surface_set_material(result.get_surface_count() - 1, CharacterParts.material(color))
	return result
