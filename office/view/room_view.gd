class_name RoomView
extends Node3D
## Laat alleen de ruimte zien waar het doel is; de rest wordt een vaag silhouet
## zonder mensen. De gang (nergens in een OfficeRoom) telt als eigen ruimte.
## Zet er één in het level en geef hem de speler als doel. Muren en kasten die
## in de weg staan regelt Cutaway, die hij zelf aanmaakt.

## Null is de gang.
signal room_changed(room: OfficeRoom)

## Leeg: de eerste in de groep "player".
@export var target: Node3D
@export var fade_time: float = 0.3
## Hoe donker de andere ruimtes worden. Bij 1 is er niets meer van te zien.
@export_range(0.0, 1.0, 0.01) var darkness: float = 0.9
## Kleur waar de andere ruimtes in verdwijnen: die van de achtergrond.
@export var dark_color: Color = Color(0.012, 0.015, 0.016)
## Laat muren en kasten zakken of vervagen die in de weg staan.
@export var cut_walls: bool = true

const MASK := preload("res://office/view/room_mask.gdshader")
const MAX_ROOMS := 24 # zelfde getal als in de shader
## Zo ver moet je over de drempel zijn voor het beeld omslaat.
const THRESHOLD := 0.2
## Zelfde rand als in de shader.
const EDGE_START := 0.17
const EDGE_END := 0.5

## Waar het doel nu is; null is de gang.
var current: OfficeRoom
var cutaway: Cutaway

var _rooms: Array[OfficeRoom] = []
## Midden en halve maat van elke ruimte, in de wereld.
var _rects: Array[Vector4] = []
## Hoe zichtbaar elke ruimte is, van 0 tot 1. De laatste is de gang.
var _shown: PackedFloat32Array = []
## Rechthoek om alle ruimtes. Daarbuiten zie je alleen iets als je er zelf staat.
var _building: Vector4
var _outside_shown: float = 0.0
var _started: bool = false
var _reveal_index: int = -1
var _reveal_left: float = 0.0
var _hidden_looks: Array[Node3D] = []
var _material := ShaderMaterial.new()


func _ready() -> void:
	add_to_group("room_view")
	_add_mask()
	if cut_walls:
		cutaway = Cutaway.new()
		add_child(cutaway)


func _exit_tree() -> void:
	for look in _hidden_looks:
		if is_instance_valid(look):
			look.show()
	_hidden_looks.clear()


func _process(delta: float) -> void:
	if target == null:
		target = get_tree().get_first_node_in_group("player")
		if target == null:
			return
	if not _started or _rooms.size() != get_tree().get_node_count_in_group("rooms"):
		refresh()
	_update_current()
	delta /= maxf(Engine.time_scale, 0.01)
	_reveal_left -= delta
	var goals := _goals()
	for i in _shown.size():
		_shown[i] = move_toward(_shown[i], float(goals[i]), delta / fade_time) if _started else float(goals[i])
	var is_outside := goals.count(true) == goals.size() or distance_outside(_building, target.global_position) > EDGE_END
	_outside_shown = move_toward(_outside_shown, float(is_outside), delta / fade_time) if _started else float(is_outside)
	_started = true
	_update_mask()
	_update_people()
	if cutaway:
		cutaway.update(goals, target.global_position, delta)


## Leest de ruimtes en het meubilair opnieuw in. Nodig als er tijdens het spel
## een muur of kast bij komt.
func refresh() -> void:
	_rooms.clear()
	_rects.clear()
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		var half := (room.global_basis * Vector3(room.size.x, 0.0, room.size.y)).abs() / 2.0
		_rooms.append(room)
		_rects.append(Vector4(room.global_position.x, room.global_position.z, half.x, half.z))
	_building = _around(_rects)
	if _rooms.size() > MAX_ROOMS:
		push_error("RoomView kan maximaal %d ruimtes aan" % MAX_ROOMS)
	_shown.resize(_rooms.size() + 1)
	_started = false
	if cutaway:
		cutaway.collect(owner if owner else get_parent(), _rects, _building)


## Toont ook de ruimte van dit punt. Blijf dit aanroepen zolang het nodig is.
func reveal(point: Vector3, time: float) -> void:
	_reveal_index = _index_of(OfficeRoom.at(get_tree(), point))
	_reveal_left = time


## Hoe goed je een plek ziet: 1 is helemaal, 0 is in het donker.
func visibility_at(point: Vector3) -> float:
	if _rooms.is_empty() or _shown.is_empty():
		return 1.0
	var result := 0.0
	var nearest := INF
	for i in _rects.size():
		var outside := distance_outside(_rects[i], point)
		nearest = minf(nearest, outside)
		result = maxf(result, _shown[i] * (1.0 - smoothstep(EDGE_START, EDGE_END, outside)))
	var beyond := distance_outside(_building, point)
	var corridor := minf(_shown[-1], maxf(_outside_shown, 1.0 - smoothstep(-0.35, -0.1, beyond)))
	return maxf(result, corridor * (1.0 - smoothstep(EDGE_START, EDGE_END, -nearest)))


## Afstand tot de rand van een ruimte; binnen is negatief.
static func distance_outside(rect: Vector4, point: Vector3) -> float:
	return maxf(absf(point.x - rect.x) - rect.z, absf(point.z - rect.y) - rect.w)


static func _around(rects: Array[Vector4]) -> Vector4:
	var area := Rect2()
	for i in rects.size():
		var half := Vector2(rects[i].z, rects[i].w)
		var rect := Rect2(Vector2(rects[i].x, rects[i].y) - half, half * 2.0)
		area = rect if i == 0 else area.merge(rect)
	var middle := area.get_center()
	return Vector4(middle.x, middle.y, area.size.x / 2.0, area.size.y / 2.0)


## Welke ruimtes zichtbaar horen te zijn; de laatste is de gang.
func _goals() -> Array[bool]:
	var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
	var all := _rooms.is_empty() or (rig != null and rig.in_overview())
	var goals: Array[bool] = []
	goals.resize(_shown.size())
	goals.fill(all)
	goals[_index_of(current)] = true
	if _reveal_left > 0.0 and _reveal_index < goals.size():
		goals[_reveal_index] = true
	return goals


func _index_of(room: OfficeRoom) -> int:
	return _rooms.find(room) if room else _rooms.size()


func _update_current() -> void:
	var point := target.global_position
	var room := OfficeRoom.at(get_tree(), point)
	if room == current:
		return
	# Op de drempel niet heen en weer schieten.
	if _started:
		var index := _index_of(current if current else room)
		var deep := distance_outside(_rects[index], point) if index < _rects.size() else INF
		if absf(deep) < THRESHOLD:
			return
	current = room
	room_changed.emit(room)


func _add_mask() -> void:
	var quad := QuadMesh.new()
	quad.material = _material
	_material.shader = MASK
	_material.render_priority = Material.RENDER_PRIORITY_MAX
	var mask := MeshInstance3D.new()
	mask.name = "Mask"
	mask.mesh = quad
	mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Altijd in beeld, waar de camera ook kijkt.
	mask.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(mask)


func _update_mask() -> void:
	var mask: MeshInstance3D = $Mask
	mask.visible = _shown.count(1.0) < _shown.size()
	if not mask.visible:
		return
	_material.set_shader_parameter("dark_color", dark_color)
	_material.set_shader_parameter("darkness", darkness)
	_material.set_shader_parameter("room_count", _rects.size())
	_material.set_shader_parameter("rooms", _rects)
	_material.set_shader_parameter("shown", _shown.slice(0, -1))
	_material.set_shader_parameter("corridor_shown", _shown[-1])
	_material.set_shader_parameter("building", _building)
	_material.set_shader_parameter("outside_shown", _outside_shown)


## Mensen in het donker zijn helemaal weg. Alleen hun uiterlijk gaat uit, zodat
## anderen "visible" van de persoon zelf kunnen gebruiken.
func _update_people() -> void:
	for person: Node3D in get_tree().get_nodes_in_group("people"):
		if person == target:
			continue
		var look := person.get_node_or_null("Look") as Node3D
		if look == null:
			continue
		var seen := visibility_at(person.global_position) > 0.02
		if not seen and look.visible:
			look.hide()
			_hidden_looks.append(look)
		elif seen and not look.visible and look in _hidden_looks:
			look.show()
			_hidden_looks.erase(look)
	_hidden_looks = _hidden_looks.filter(is_instance_valid)
