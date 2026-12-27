class_name Spill
extends Reactive
## Plas op de vloer. Nat is altijd waar; met SLIPPERY glijd je erop uit, en als
## hij onder stroom komt te staan, is iedereen erin geweest. Een muur houdt hem
## tegen. Zonder verdere instellingen ligt hij er meteen en blijft hij liggen.

## Iemand is hierop uitgegleden.
signal person_slipped(person: Person)

const CAUSE := &"electrocution"
const PEOPLE_LAYERS := 10 # speler en personeel
const WALL_LAYER := 1
const SHADER := preload("res://core/spill.gdshader")
const SEGMENTS := 64

@export var radius: float = 1.0
@export var color: Color = Color(0.45, 0.6, 0.7, 0.55)
## Hoeveel schuim erop staat.
@export_range(0.0, 1.0, 0.05) var foam: float = 0.0

@export_group("Uitlopen en opdrogen")
## Zo lang duurt het uitlopen. 0: hij ligt er meteen.
@export var flow_time: float = 0.0
## Punt op de vloer (lokaal) waar hij vandaan komt.
@export var source: Vector3 = Vector3.ZERO
## Daarna droogt hij op. 0: hij blijft liggen.
@export var lifetime: float = 0.0
@export var dry_time: float = 7.0

@export_group("Uitglijden")
## Zo vaak glijdt dezelfde persoon uit; daarna kijkt hij waar hij loopt. 0: altijd.
@export var max_slips: int = 0

## Wie hier nooit over uitglijdt.
var immune: Array[Person] = []
var age: float = 0.0
## 0 is nat, 1 is weg.
var dryness: float = 0.0

var _material := ShaderMaterial.new()
var _shape := CylinderShape3D.new()
var _collision := CollisionShape3D.new()
var _visual := MeshInstance3D.new()
## Wie er nu in staat en al is uitgegleden (of er glijdend in kwam).
var _had_turn: Dictionary[Node3D, bool] = {}
var _slips: Dictionary[Person, int] = {}


func _ready() -> void:
	collision_mask = PEOPLE_LAYERS
	if not traits.has(Traits.Type.WET):
		traits.append(Traits.Type.WET)
	_build()
	super()
	body_entered.connect(_affect)
	body_exited.connect(func(body: Node3D) -> void: _had_turn.erase(body))
	traits_changed.connect(_on_traits_changed)
	# Muren die tegelijk met de plas verschijnen, zijn nu nog niet te vinden.
	_fit_to_walls.call_deferred()


func _physics_process(delta: float) -> void:
	age += delta
	if lifetime > 0.0 and age > lifetime:
		dryness += delta / dry_time
	if dryness >= 1.0:
		queue_free()
		return
	if age <= flow_time + delta or dryness > 0.0:
		_resize()
	if has_trait(Traits.Type.SLIPPERY):
		for body in get_overlapping_bodies():
			_affect(body)


## Een stukje opdweilen: 1 is de hele plas.
func wipe(amount: float) -> void:
	dryness = minf(dryness + amount, 1.0)


## Midden van wat er nu ligt, in de wereld.
func center() -> Vector3:
	return to_global(source * (1.0 - _flowed()))


## Straal van wat er nu ligt.
func current_radius() -> float:
	return maxf(radius * _flowed() * (1.0 - 0.6 * dryness), 0.05)


## Eerst snel, dan steeds trager.
func _flowed() -> float:
	if flow_time <= 0.0 or age >= flow_time:
		return 1.0
	return 1.0 - pow(1.0 - age / flow_time, 2.5)


func _build() -> void:
	_shape.height = 0.4
	_collision.shape = _shape
	add_child(_collision)

	_material.shader = SHADER
	_material.set_shader_parameter("tint", color)
	_material.set_shader_parameter("foam", foam)
	_material.set_shader_parameter("seed", randf() * 50.0)
	_visual.position.y = 0.017
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reaches: PackedFloat32Array = []
	reaches.resize(SEGMENTS)
	reaches.fill(radius)
	_visual.mesh = _fan(reaches)
	add_child(_visual)
	_resize()


func _resize() -> void:
	var middle := source * (1.0 - _flowed())
	_shape.radius = current_radius()
	_collision.position = middle + Vector3.UP * 0.2
	_material.set_shader_parameter("spot", Vector3(middle.x, middle.z, current_radius()))
	_material.set_shader_parameter("dryness", dryness)


## Water loopt niet door een muur: knip de plas daar af.
func _fit_to_walls() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var reaches: PackedFloat32Array = []
	var is_cut := false
	for i in SEGMENTS:
		var edge := Vector3(radius, 0.0, 0.0).rotated(Vector3.UP, TAU * i / SEGMENTS)
		var hit := _wall_before(to_global(edge))
		is_cut = is_cut or not hit.is_empty()
		reaches.append(radius if hit.is_empty() else _flat(to_local(hit.position)).length())
	if is_cut:
		_visual.mesh = _fan(reaches)


func _fan(reaches: PackedFloat32Array) -> ArrayMesh:
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	for i in SEGMENTS:
		var next := (i + 1) % SEGMENTS
		points.append(Vector3.ZERO)
		points.append(Vector3(reaches[next], 0.0, 0.0).rotated(Vector3.UP, TAU * next / SEGMENTS))
		points.append(Vector3(reaches[i], 0.0, 0.0).rotated(Vector3.UP, TAU * i / SEGMENTS))
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material)
	return mesh


## De muur tussen het midden van de plas en een punt, of leeg.
func _wall_before(point: Vector3) -> Dictionary:
	var from := global_position + Vector3.UP * 0.25
	var to := Vector3(point.x, from.y, point.z)
	if from.distance_to(to) < 0.05:
		return {}
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, WALL_LAYER))


func _on_traits_changed() -> void:
	_material.set_shader_parameter("live", float(has_trait(Traits.Type.POWERED)))
	for body in get_overlapping_bodies():
		_affect(body)


func _affect(body: Node3D) -> void:
	var health := Health.of(body)
	if health == null or health.is_dead:
		return
	if has_trait(Traits.Type.POWERED):
		if _wall_before(body.global_position).is_empty():
			health.take_damage(INF, CAUSE)
	elif has_trait(Traits.Type.SLIPPERY) and body is Person:
		_trip(body)


## Eén keer per bezoek. Wie zit, blijft zitten; die is aan de beurt zodra hij
## opstaat.
func _trip(person: Person) -> void:
	if _had_turn.has(person) or person in immune or person.is_seated or person.is_changing_seat():
		return
	if max_slips > 0 and _slips.get(person, 0) >= max_slips:
		return
	if not _wall_before(person.global_position).is_empty():
		return
	_had_turn[person] = true
	if person.is_slipping():
		return
	_slips[person] = _slips.get(person, 0) + 1
	person.slip()
	person_slipped.emit(person)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
