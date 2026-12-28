class_name Cutaway
extends Node3D
## Haalt weg wat tussen de camera en de zichtbare ruimte staat. Muren zakken tot
## een lage rand, de rest vervaagt. Wat in de ruimte zelf voor de speler staat,
## wordt alleen doorschijnend. Schaduwen en botsingen veranderen niet.
## RoomView maakt en bestuurt dit.

const RIM := 0.3
## Lager dan dit staat nooit in de weg.
const LOW := 0.4
## Strook langs de rand van een ruimte die bij de muur hoort.
const MARGIN := 0.35
## Hoger dan dit is een kast; een bureau met schotje blijft eronder.
const TALL := 1.25
## Zoveel ruimte houden we vrij aan de camerakant van een ruimte.
const FRONT := 1.0
## Smallere spleten tussen twee ruimtes zijn geen gang.
const CORRIDOR_MARGIN := 0.6
const FADE_TIME := 0.3
## Hoe doorschijnend een kast voor de speler wordt.
const GHOST := 0.8
## Wat zo hoog begint, hangt aan het plafond: dat mag helemaal weg.
const HANGING := 2.2
## Zelfde laag als de bovenkanten in het omhulsel: licht van buiten slaat die over.
const CAP_LAYERS := 2
const CHECK_TIME := 0.1
## Wat de speler zelf draagt, staat nooit in de weg.
const CARRIED_GROUP := &"in_hand"
## Zo lang blijft iets nog weg als het niet meer in de weg staat.
const HOLD_TIME := 0.4
## Losse onderdelen van één voorwerp vervagen samen, tot deze maat.
const MAX_OBJECT := 4.0

class Blocker:
	var parts: Array[GeometryInstance3D] = []
	var start: Transform3D
	var box: AABB
	var is_wall: bool = false
	## Ruimte waar het in staat (de laatste is de gang), of -1 op een rand.
	var home: int = -1
	var is_clear: bool = false # van zichzelf al doorzichtig
	## Per ruimte: staat dit ervoor?
	var hides: Array[bool] = []
	var stub: MeshInstance3D
	var cut: float = 0.0
	var hold: float = 0.0
	var goal: float = 0.0
	var old_shadows: PackedInt32Array = []
	var old_layers: PackedInt32Array = []

var _blockers: Array[Blocker] = []
var _rects: Array[Vector4] = []
var _building: Vector4
var _check_left: float = 0.0
var _last_goals: Array[bool] = []
var _cap_material := StandardMaterial3D.new()


func _ready() -> void:
	_cap_material.albedo_color = Color(0.018, 0.02, 0.022)
	_cap_material.roughness = 0.95


func _exit_tree() -> void:
	_restore()


## Zoekt alles wat in de weg kan staan. rects: midden en halve maat per ruimte,
## building: hetzelfde voor alles samen.
func collect(level: Node, rects: Array[Vector4], building: Vector4) -> void:
	_restore()
	_rects = rects
	_building = building
	var objects: Dictionary[Node, Blocker] = {}
	_search(level, false, objects)
	var singles: Array[Blocker] = []
	for blocker in _blockers:
		_measure(blocker)
		if maxf(blocker.box.size.x, blocker.box.size.z) > MAX_OBJECT and blocker.parts.size() > 1:
			for part in blocker.parts:
				var single := _new_blocker(part, false)
				_measure(single)
				singles.append(single)
			blocker.parts.clear()
	_blockers.append_array(singles)
	_blockers = _blockers.filter(func(blocker: Blocker) -> bool:
		return not blocker.parts.is_empty() and blocker.box.end.y > LOW)
	for blocker in _blockers:
		_find_hidden_rooms(blocker)
	_last_goals = []


## Elk frame, met de zichtbare ruimtes (de laatste is de gang).
func update(shown: Array[bool], player: Vector3, delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0 or shown != _last_goals:
		_check_left = CHECK_TIME
		_last_goals = shown.duplicate()
		_check(shown, player)
	for blocker in _blockers:
		if blocker.goal == 0.0 and blocker.cut > 0.0 and blocker.hold > 0.0:
			blocker.hold -= delta
		elif blocker.cut != blocker.goal:
			blocker.cut = move_toward(blocker.cut, blocker.goal, delta / FADE_TIME)
			_show_cut(blocker)


## Hoeveel er van dit voorwerp weg is: 0 is niets, 1 is helemaal.
func cut_of(part: GeometryInstance3D) -> float:
	for blocker in _blockers:
		if part in blocker.parts:
			return blocker.cut
	return 0.0


func _check(shown: Array[bool], player: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_camera := camera.global_basis.z * 12.0
	var side := camera.global_basis.x * 0.25
	# Borst en hoofd, over de hele breedte.
	var rays: Array[Vector3] = []
	var low_rays: Array[Vector3] = [player + Vector3.UP * 0.6 - side, player + Vector3.UP * 0.6 + side]
	for height: float in [1.2, 1.65]:
		for shift: float in [-1.0, 0.0, 1.0]:
			rays.append(player + Vector3.UP * height + side * shift)
	var alive: Array[Blocker] = []
	for blocker in _blockers:
		if not blocker.parts.all(is_instance_valid):
			_forget(blocker)
			continue
		alive.append(blocker)
		if not blocker.is_wall and blocker.parts[0].global_transform != blocker.start:
			_measure(blocker)
			_find_hidden_rooms(blocker)
		var goal := 0.0
		if blocker.parts[0].owner != null and blocker.parts[0].owner.is_in_group(CARRIED_GROUP):
			blocker.goal = 0.0
			continue
		# Meubels in een zichtbare ruimte blijven staan, ook voor een andere ruimte.
		var stays := blocker.home >= 0 and shown[blocker.home]
		for i in shown.size():
			if not stays and shown[i] and i < blocker.hides.size() and blocker.hides[i]:
				goal = 1.0
				break
		if goal == 0.0 and blocker.box.end.y > 1.0 and not blocker.is_clear:
			# Achter een bureau zie je zijn benen niet; een kast moet helemaal wijken.
			for from in rays if blocker.box.end.y < TALL else rays + low_rays:
				if blocker.box.intersects_segment(from, from + to_camera) != null:
					goal = 1.0 if blocker.is_wall or blocker.box.position.y > HANGING else GHOST
					break
		blocker.goal = goal
		if goal > 0.0:
			blocker.hold = HOLD_TIME
	_blockers = alive


func _search(node: Node, is_static: bool, objects: Dictionary[Node, Blocker]) -> void:
	if node == self or node is RoomView or node is CanvasItem or node is CharacterBody3D or node is RigidBody3D:
		return
	is_static = is_static or node.is_in_group("nav_static")
	var part := node as GeometryInstance3D
	if part and _counts(part):
		var object := objects.get(part.owner) as Blocker if part.owner else null
		if is_static or object == null:
			object = _new_blocker(part, is_static)
			_blockers.append(object)
			if not is_static and part.owner:
				objects[part.owner] = object
		else:
			object.parts.append(part)
	if not node is CSGShape3D: # de buitenste vorm tekent alles
		for child in node.get_children():
			_search(child, is_static, objects)


func _counts(part: GeometryInstance3D) -> bool:
	return not part is GPUParticles3D and not part is CPUParticles3D \
			and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _new_blocker(part: GeometryInstance3D, is_static: bool) -> Blocker:
	var blocker := Blocker.new()
	blocker.parts.append(part)
	blocker.is_wall = is_static
	return blocker


func _measure(blocker: Blocker) -> void:
	blocker.start = blocker.parts[0].global_transform
	blocker.is_clear = true
	for i in blocker.parts.size():
		var part := blocker.parts[i]
		var local := part.get_aabb()
		if part is CSGBox3D: # het blok zelf is pas later klaar
			local = AABB(-part.size / 2.0, part.size)
		var box := part.global_transform * local
		blocker.box = box if i == 0 else blocker.box.merge(box)
		blocker.is_clear = blocker.is_clear and _is_clear(part)


## Glas, licht en stof verbergen niemand.
func _is_clear(part: GeometryInstance3D) -> bool:
	if part is Label3D:
		return true
	var material := _material_of(part)
	if material is ShaderMaterial:
		return material.shader != null and ("blend_add" in material.shader.code or "ALPHA" in material.shader.code)
	return material is BaseMaterial3D and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


func _material_of(part: GeometryInstance3D) -> Material:
	if part.material_override:
		return part.material_override
	if part is CSGBox3D:
		return part.material
	if part is MeshInstance3D and part.mesh and part.mesh.get_surface_count() > 0:
		return part.get_active_material(0)
	return null


## Rekent uit voor welke ruimtes dit voorwerp op de vloer in beeld staat. Een
## punt op hoogte y bedekt de vloer op afstand y langs de kijkrichting.
func _find_hidden_rooms(blocker: Blocker) -> void:
	blocker.hides.resize(_rects.size() + 1)
	blocker.hides.fill(false)
	blocker.home = -1
	if _rects.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward := -camera.global_basis.z
	var slope := Vector3(forward.x, 0.0, forward.z) / -forward.y
	var box := blocker.box
	var center := box.get_center()
	# Een latei hoort bij de muur eronder, dus die telt vanaf de vloer mee.
	var bottom := RIM if blocker.is_wall else maxf(box.position.y, RIM)
	var nearest := INF
	for i in _rects.size():
		var outside := RoomView.distance_outside(_rects[i], center)
		nearest = minf(nearest, outside)
		if not blocker.is_wall and outside < -MARGIN:
			blocker.home = i
			continue
		var rect := _rects[i]
		var half := Vector3(rect.z - MARGIN + box.size.x / 2.0, 1.0, rect.w - MARGIN + box.size.z / 2.0)
		var area := AABB(Vector3(rect.x, 0.0, rect.y) - half, half * 2.0)
		var foot := Vector3(center.x, 0.0, center.z)
		# Neem de strook vóór de ruimte mee, dan valt er niets half overheen.
		area = area.merge(AABB(area.position - Vector3(slope.x, 0.0, slope.z).normalized() * FRONT, area.size))
		blocker.hides[i] = area.intersects_segment(foot + slope * bottom, foot + slope * box.end.y) != null
	if not blocker.is_wall and nearest >= MARGIN:
		blocker.home = _rects.size()
	else:
		blocker.hides[-1] = _hides_corridor(box, slope, bottom)


## De gang is geen rechthoek; kijk daarom op een raster van punten.
func _hides_corridor(box: AABB, slope: Vector3, bottom: float) -> bool:
	var across := ceili(box.size.x / 0.5)
	var deep := ceili(box.size.z / 0.5)
	var up := ceili((box.end.y - bottom) / 0.5)
	for ix in across + 1:
		for iz in deep + 1:
			for iy in up + 1:
				var point := box.position + box.size * Vector3(float(ix) / across, 0.0, float(iz) / deep)
				point += slope * lerpf(bottom, box.end.y, float(iy) / up)
				if _is_corridor(point):
					return true
	return false


func _is_corridor(point: Vector3) -> bool:
	if RoomView.distance_outside(_building, point) > 0.0:
		return false
	for rect in _rects:
		if RoomView.distance_outside(rect, point) < CORRIDOR_MARGIN:
			return false
	return true


func _show_cut(blocker: Blocker) -> void:
	if blocker.old_shadows.is_empty():
		for part in blocker.parts:
			blocker.old_shadows.append(part.cast_shadow)
			blocker.old_layers.append(part.layers)
		if blocker.is_wall and _is_low_box(blocker):
			_add_stub(blocker)
	if blocker.stub:
		_set_height(blocker, lerpf(blocker.box.size.y, RIM, smoothstep(0.0, 1.0, blocker.cut)))
	for i in blocker.parts.size():
		var part := blocker.parts[i]
		part.transparency = 0.0 if blocker.stub else blocker.cut
		_set_hidden(blocker, i, blocker.cut >= 1.0 or (blocker.stub != null and blocker.cut > 0.0))
	if blocker.cut == 0.0:
		if blocker.stub:
			blocker.stub.queue_free()
			blocker.stub = null
		blocker.old_shadows.clear()
		blocker.old_layers.clear()


## Uit beeld, maar de schaduw blijft.
func _set_hidden(blocker: Blocker, index: int, hide_it: bool) -> void:
	var part := blocker.parts[index]
	var shadow := blocker.old_shadows[index]
	if shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		part.layers = 0 if hide_it else blocker.old_layers[index]
	else:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide_it else shadow


## Rechtopstaande blokken op de vloer kunnen zakken.
func _is_low_box(blocker: Blocker) -> bool:
	var part := blocker.parts[0]
	return blocker.box.position.y < 0.1 and part.global_basis.y.normalized().y > 0.99 \
			and (part is CSGBox3D or (part is MeshInstance3D and part.mesh is BoxMesh))


## Zet een zelfde blok op de plek van de muur, dat wel kan zakken.
func _add_stub(blocker: Blocker) -> void:
	var part := blocker.parts[0]
	var size: Vector3 = part.size if part is CSGBox3D else part.mesh.size
	blocker.stub = _add_box(self, Vector3(size.x, 1.0, size.z), _material_of(part))
	blocker.stub.layers = part.layers
	blocker.stub.global_transform = part.global_transform
	var cap := _add_box(blocker.stub, Vector3(size.x, 0.0, size.z), _cap_material)
	cap.name = "Cap"
	cap.layers = CAP_LAYERS


func _add_box(parent: Node, size: Vector3, material: Material) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = size
	box.material_override = material
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(box)
	return box


func _set_height(blocker: Blocker, height: float) -> void:
	var stub := blocker.stub
	stub.scale.y = height
	stub.global_position.y = blocker.box.position.y + height / 2.0
	var cap: MeshInstance3D = stub.get_node("Cap")
	cap.position.y = 0.5 + 0.003 / height


func _restore() -> void:
	for blocker in _blockers:
		_forget(blocker)
	_blockers.clear()


func _forget(blocker: Blocker) -> void:
	for i in blocker.old_shadows.size():
		if is_instance_valid(blocker.parts[i]):
			blocker.parts[i].transparency = 0.0
			_set_hidden(blocker, i, false)
	if is_instance_valid(blocker.stub):
		blocker.stub.queue_free()
