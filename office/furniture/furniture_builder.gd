class_name FurnitureBuilder
extends RefCounted
## Bouwt meshes uit eenvoudige, afgeschuinde vormen. Alles met hetzelfde materiaal
## komt in één surface, zodat een heel meubel maar een paar draw calls kost.
## Hoeken zijn in graden, maten in meters.

const MATERIALS := "res://office/furniture/materials/%s.tres"

## Verschuift en draait alles wat hierna wordt toegevoegd.
var origin := Transform3D.IDENTITY

var _surfaces: Dictionary[String, Dictionary] = {}


static func pose(position: Vector3, degrees := Vector3.ZERO, scale := 1.0) -> Transform3D:
	var angles := degrees * (PI / 180.0)
	return Transform3D(Basis.from_euler(angles).scaled(Vector3.ONE * scale), position)


## Blok met afgeschuinde randen. De randen nemen de normaal van de vlakken over en
## lijken daardoor rond. top_scale maakt de bovenkant smaller of breder.
func box(material: String, size: Vector3, center: Vector3, bevel := 0.008,
		degrees := Vector3.ZERO, top_scale := Vector2.ONE) -> void:
	var place := origin * pose(center, degrees)
	var half := size * 0.5
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.95)
	var points := {}
	for axis in 3:
		for corner in 8:
			var signs := Vector3(_side(corner & 1), _side(corner & 2), _side(corner & 4))
			var point := signs * (half - Vector3.ONE * cut)
			point[axis] = signs[axis] * half[axis]
			var up := point.y / size.y + 0.5
			point.x *= lerpf(1.0, top_scale.x, up)
			point.z *= lerpf(1.0, top_scale.y, up)
			points[Vector2i(axis, corner)] = place * point
	var middle := place * Vector3.ZERO
	var normals := {}
	for axis in 3:
		var u := 1 << ((axis + 1) % 3)
		var v := 1 << ((axis + 2) % 3)
		for side: int in [0, 1 << axis]:
			var a: Vector3 = points[Vector2i(axis, side)]
			var b: Vector3 = points[Vector2i(axis, side | u)]
			var c: Vector3 = points[Vector2i(axis, side | u | v)]
			var d: Vector3 = points[Vector2i(axis, side | v)]
			var normal := (b - a).cross(d - a).normalized()
			if normal.dot(a + c - middle * 2.0) < 0.0:
				normal = -normal
			normals[Vector2i(axis, side)] = normal
			_quad(material, [a, b, c, d], [normal, normal, normal, normal])
	if cut <= 0.0:
		return
	for axis in 3:
		var one := (axis + 1) % 3
		var two := (axis + 2) % 3
		for one_side: int in [0, 1 << one]:
			for two_side: int in [0, 1 << two]:
				var low := one_side | two_side
				var high := low | (1 << axis)
				var n1: Vector3 = normals[Vector2i(one, one_side)]
				var n2: Vector3 = normals[Vector2i(two, two_side)]
				_quad(material, [points[Vector2i(one, low)], points[Vector2i(one, high)],
						points[Vector2i(two, high)], points[Vector2i(two, low)]], [n1, n1, n2, n2])
	for corner in 8:
		_triangle(material,
				[points[Vector2i(0, corner)], points[Vector2i(1, corner)], points[Vector2i(2, corner)]],
				[normals[Vector2i(0, corner & 1)], normals[Vector2i(1, corner & 2)],
				normals[Vector2i(2, corner & 4)]])


## Kussen: blok met echt ronde hoeken. bend(punt) -> punt mag het vervormen.
func cushion(material: String, size: Vector3, center: Vector3, radius: float,
		degrees := Vector3.ZERO, bend := Callable()) -> void:
	var place := origin * pose(center, degrees)
	var half := size * 0.5
	var triangles: Array[PackedVector3Array] = []
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var u_lines := _cushion_lines(half[u], radius)
		var v_lines := _cushion_lines(half[v], radius)
		for side: float in [-1.0, 1.0]:
			var grid := {}
			for i in u_lines.size():
				for j in v_lines.size():
					var point := Vector3.ZERO
					point[axis] = side * half[axis]
					point[u] = u_lines[i]
					point[v] = v_lines[j]
					var limit := half - Vector3.ONE * radius
					var inner := point.clamp(-limit, limit)
					point = inner + (point - inner).normalized() * radius
					grid[Vector2i(i, j)] = bend.call(point) if bend.is_valid() else point
			for i in u_lines.size() - 1:
				for j in v_lines.size() - 1:
					var a: Vector3 = grid[Vector2i(i, j)]
					var b: Vector3 = grid[Vector2i(i + 1, j)]
					var c: Vector3 = grid[Vector2i(i + 1, j + 1)]
					var d: Vector3 = grid[Vector2i(i, j + 1)]
					if side < 0.0:
						triangles.append(PackedVector3Array([a, c, b]))
						triangles.append(PackedVector3Array([a, d, c]))
					else:
						triangles.append(PackedVector3Array([a, b, c]))
						triangles.append(PackedVector3Array([a, c, d]))
	var sums := {}
	for triangle in triangles:
		var normal := (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0])
		for point in triangle:
			var key := point.snappedf(0.0001)
			sums[key] = sums.get(key, Vector3.ZERO) + normal
	for triangle in triangles:
		var corners := []
		var corner_normals := []
		for point in triangle:
			corners.append(place * point)
			corner_normals.append((place.basis * Vector3(sums[point.snappedf(0.0001)])).normalized())
		_triangle(material, corners, corner_normals)


## Draait een profiel van (straal, hoogte) rond de y-as, van onder naar boven.
func lathe(material: String, profile: Array[Vector2], base: Vector3, segments := 14,
		degrees := Vector3.ZERO) -> void:
	var place := origin * pose(base, degrees)
	var profile_normals: Array[Vector2] = []
	for i in profile.size():
		var total := Vector2.ZERO
		for j: int in [i - 1, i]:
			if j >= 0 and j + 1 < profile.size():
				var step := profile[j + 1] - profile[j]
				# Lange stukken wegen zwaarder: vlakken blijven vlak, randen worden rond.
				total += Vector2(step.y, -step.x) * step.length() * step.length()
		profile_normals.append(total.normalized())
	for segment in segments:
		var from := Vector3.RIGHT.rotated(Vector3.UP, TAU * segment / segments)
		var to := Vector3.RIGHT.rotated(Vector3.UP, TAU * (segment + 1) / segments)
		for i in profile.size() - 1:
			var corners := []
			var corner_normals := []
			for entry: Array in [[i, from], [i, to], [i + 1, to], [i + 1, from]]:
				var point: Vector2 = profile[entry[0]]
				var normal: Vector2 = profile_normals[entry[0]]
				var out: Vector3 = entry[1]
				corners.append(place * (out * point.x + Vector3.UP * point.y))
				corner_normals.append((place.basis * (out * normal.x + Vector3.UP * normal.y)).normalized())
			_quad(material, corners, corner_normals)


## Cilinder met afgeschuinde randen, base is het midden van de onderkant.
func cylinder(material: String, radius: float, height: float, base: Vector3, bevel := 0.004,
		segments := 14, degrees := Vector3.ZERO, top_radius := -1.0) -> void:
	var top := radius if top_radius < 0.0 else top_radius
	lathe(material, [Vector2(0, 0), Vector2(radius - bevel, 0), Vector2(radius, bevel),
			Vector2(top, height - bevel), Vector2(top - bevel, height), Vector2(0, height)],
			base, segments, degrees)


## Buis langs punten, voor kabels, stangen en stengels.
func tube(material: String, points: PackedVector3Array, radius: float, sides := 6,
		end_radius := -1.0) -> void:
	var last := radius if end_radius < 0.0 else end_radius
	var across := Vector3.UP
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		across = across - along * across.dot(along)
		if across.length() < 0.01:
			across = along.cross(Vector3.RIGHT)
			if across.length() < 0.01:
				across = along.cross(Vector3.BACK)
		across = across.normalized()
		var thickness := lerpf(radius, last, float(i) / (points.size() - 1))
		var ring := PackedVector3Array()
		var ring_normal := PackedVector3Array()
		for side in sides:
			var normal := across.rotated(along, TAU * side / sides)
			ring.append(origin * (points[i] + normal * thickness))
			ring_normal.append((origin.basis * normal).normalized())
		rings.append(ring)
		ring_normals.append(ring_normal)
	for i in points.size() - 1:
		for side in sides:
			var next := (side + 1) % sides
			_quad(material, [rings[i][side], rings[i][next], rings[i + 1][next], rings[i + 1][side]],
					[ring_normals[i][side], ring_normals[i][next],
					ring_normals[i + 1][next], ring_normals[i + 1][side]])


## Vlak plaatje dat naar +Z kijkt, met een uitsnede (0-1) van de textuur.
func picture(material: String, size: Vector2, center: Vector3, degrees := Vector3.ZERO,
		region := Rect2(0, 0, 1, 1)) -> void:
	var place := origin * pose(center, degrees)
	var half := size * 0.5
	var normal := (place.basis * Vector3.BACK).normalized()
	var end := region.end
	_quad(material, [place * Vector3(-half.x, half.y, 0), place * Vector3(half.x, half.y, 0),
			place * Vector3(half.x, -half.y, 0), place * Vector3(-half.x, -half.y, 0)],
			[normal, normal, normal, normal],
			[region.position, Vector2(end.x, region.position.y), end, Vector2(region.position.x, end.y)])


## Blad langs een ruggengraat. notches geeft inkepingen, fold klapt het in een V.
func leaf(material: String, spine: PackedVector3Array, width: float, fold := 0.25,
		notches := 0.0) -> void:
	var rows := []
	var count := spine.size()
	for i in count:
		var t := float(i) / (count - 1)
		var along := (spine[mini(i + 1, count - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.UP)
		side = Vector3.RIGHT if side.length() < 0.05 else side.normalized()
		var up := side.cross(along).normalized()
		var reach := width * 0.5 * pow(sin(PI * pow(t, 0.62)), 0.8) if t > 0.0 and t < 1.0 else 0.0
		if notches > 0.0 and i % 2 == 0:
			reach *= 1.0 - notches
		rows.append([spine[i] + side * reach + up * reach * fold, spine[i],
				spine[i] - side * reach + up * reach * fold, up, side])
	for i in count - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for half: int in [0, 1]:
			var lean: float = 1.0 if half == 0 else -1.0
			var n1: Vector3 = (origin.basis * (a[3] - a[4] * fold * lean)).normalized()
			var n2: Vector3 = (origin.basis * (b[3] - b[4] * fold * lean)).normalized()
			_quad(material, [origin * Vector3(a[half]), origin * Vector3(a[half + 1]),
					origin * Vector3(b[half + 1]), origin * Vector3(b[half])], [n1, n1, n2, n2])


## Prop papier.
func crumple(material: String, center: Vector3, radius: float, rng: RandomNumberGenerator) -> void:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 7
	ball.rings = 3
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var moved := {}
	for i: int in range(0, arrays[Mesh.ARRAY_INDEX].size(), 3):
		var corners := []
		for j in 3:
			var point := points[arrays[Mesh.ARRAY_INDEX][i + j]]
			var key := point.snappedf(0.0005)
			if not moved.has(key):
				moved[key] = point * rng.randf_range(0.7, 1.15)
			corners.append(origin * (center + Vector3(moved[key])))
		var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
		if normal.length() < 0.0000001:
			continue
		normal = normal.normalized()
		if normal.dot(corners[0] - origin * center) < 0.0:
			normal = -normal
		_triangle(material, corners, [normal, normal, normal])


## Vloeiende lijn door een paar punten.
static func smooth(points: Array[Vector3], steps := 5) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in points.size() - 1:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, points.size() - 1)]
		for step in steps:
			result.append(points[i].cubic_interpolate(points[i + 1], before, after, float(step) / steps))
	result.append(points[-1])
	return result


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for material: String in _surfaces:
		var surface := _surfaces[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(surface.points)
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(surface.normals)
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(surface.uvs)
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.index()
		tool.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, material)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load(MATERIALS % material))
	return mesh


func _side(bit: int) -> float:
	return 1.0 if bit else -1.0


func _cushion_lines(half: float, radius: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in 2:
		result.append(-half + radius * i / 2.0)
	for i in 5:
		result.append(lerpf(-half + radius, half - radius, i / 4.0))
	for i in 2:
		result.append(half - radius * (1 - i) / 2.0)
	return result


func _quad(material: String, corners: Array, normals: Array, uvs := []) -> void:
	var picks := uvs if not uvs.is_empty() else [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	_triangle(material, [corners[0], corners[1], corners[2]], [normals[0], normals[1], normals[2]],
			[picks[0], picks[1], picks[2]])
	_triangle(material, [corners[0], corners[2], corners[3]], [normals[0], normals[2], normals[3]],
			[picks[0], picks[2], picks[3]])


## Draait de volgorde zo nodig om, zodat de voorkant altijd aan de kant van de normaal ligt.
func _triangle(material: String, corners: Array, normals: Array, uvs := []) -> void:
	var a: Vector3 = corners[0]
	var facing := (Vector3(corners[1]) - a).cross(Vector3(corners[2]) - a)
	if facing.length_squared() < 1e-16:
		return
	if not _surfaces.has(material):
		_surfaces[material] = {"points": [], "normals": [], "uvs": []}
	var surface := _surfaces[material]
	var order := [0, 1, 2]
	if facing.dot(Vector3(normals[0]) + Vector3(normals[1]) + Vector3(normals[2])) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		surface.points.append(corners[i])
		surface.normals.append(normals[i])
		surface.uvs.append(uvs[i] if not uvs.is_empty() else Vector2.ZERO)
