class_name SudsPuddle
extends Spill
## Large slippery puddle of suds. If someone slips, SlipShow takes care of the rest.
## The first one who runs does not survive it; the rest break their fall on him. With a warning sign everyone watches out.
## Usable on its own: put suds_puddle.tscn on the floor, or call pour().

const SCENE := "res://office/accidents/suds/suds_puddle.tscn"
## This much slower the player walks through it.
const CAREFUL := 0.55
const BUBBLES := 34
## Faster than this is running, just as in the movements of Person.
const RUN_PACE := 2.4
## This slowly people go past the sign.
const CAREFUL_PACE := 0.9

var _announced: bool = false
## One death per puddle: otherwise one fire alarm costs the whole department.
var _has_victim: bool = false
var _careful_player: Consultant
var _player_speed: float
## Per bubble: spot (x, z), size, and when it pops.
var _bubbles: Array[Vector4] = []

@onready var _domes: MultiMeshInstance3D = $Domes
@onready var _floating: CPUParticles3D = $Floating


## Pours a puddle at `from`, which runs off in `direction`. It stays on this
## side of a wall.
static func pour(parent: Node, from: Vector3, direction: Vector3) -> SudsPuddle:
	var puddle: SudsPuddle = load(SCENE).instantiate()
	parent.add_child(puddle)
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var away := puddle.radius * 0.95
	var start := from + Vector3.UP * 0.25
	var ray := PhysicsRayQueryParameters3D.create(start, start + flat * (away + 0.35), WALL_LAYER)
	var hit := puddle.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		away = maxf(start.distance_to(hit.position) - 0.35, 0.0)
	puddle.global_transform = Transform3D(Basis.IDENTITY, from + flat * away)
	puddle.reset_physics_interpolation()
	puddle.source = -flat * away
	puddle._resize()
	return puddle


func _ready() -> void:
	add_to_group("suds_puddles")
	super()
	person_slipped.connect(_on_person_slipped)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _domes.multimesh.mesh
	multi.instance_count = BUBBLES
	_domes.multimesh = multi
	for i in BUBBLES:
		_bubbles.append(_new_bubble())


func _exit_tree() -> void:
	_let_player_go()


## Is there a warning sign next to it, on this side of the wall?
func is_marked() -> bool:
	for board: FloorSign in get_tree().get_nodes_in_group("floor_signs"):
		if board.is_standing() and Reach.flat_distance(board.global_position, center()) < FloorSign.REACH \
				and _wall_before(board.global_position).is_empty():
			return true
	return false


## Is he running of his own accord? Whoever is already sliding does not count.
static func is_running(person: Person) -> bool:
	return not person.is_helpless() and person.is_walking and not person.is_slipping() and _flat(person.velocity).length() > RUN_PACE


func _trip(person: Person) -> void:
	if not is_marked():
		super(person)
	elif person.is_walking and person not in immune:
		var pace := _flat(person.velocity).limit_length(CAREFUL_PACE)
		person.velocity = Vector3(pace.x, person.velocity.y, pace.z)


func _physics_process(delta: float) -> void:
	super(delta)
	var player: Consultant = null
	for body in get_overlapping_bodies():
		if body is Consultant:
			player = body
	if player != _careful_player:
		_let_player_go()
		if player != null:
			_careful_player = player
			_player_speed = player.speed
			player.speed = _player_speed * CAREFUL


func _process(_delta: float) -> void:
	var middle := to_local(center())
	for i in BUBBLES:
		var bubble := _bubbles[i]
		if age > bubble.w:
			bubble = _new_bubble()
			_bubbles[i] = bubble
		var place := Vector2(bubble.x, bubble.y)
		var is_wet := place.distance_to(Vector2(middle.x, middle.z)) < current_radius() * 0.8
		var grown := smoothstep(0.0, 0.25, bubble.w - age) if is_wet else 0.0
		grown *= smoothstep(1.0, 0.4, dryness)
		_domes.multimesh.set_instance_transform(i, Transform3D(
				Basis.from_scale(Vector3.ONE * maxf(bubble.z * grown, 0.0001)), Vector3(place.x, 0.0, place.y)))
	_floating.emitting = dryness < 0.4


func _new_bubble() -> Vector4:
	var place := Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * radius * 0.85
	# Not through a wall.
	if is_inside_tree() and age > 0.0 and not _wall_before(to_global(Vector3(place.x, 0.0, place.y))).is_empty():
		place = Vector2.ZERO
	return Vector4(place.x, place.y, 0.035 + 0.1 * pow(randf(), 2.0), age + randf_range(1.5, 7.0))


func _let_player_go() -> void:
	if is_instance_valid(_careful_player):
		_careful_player.speed = _player_speed
	_careful_player = null


func _on_person_slipped(person: Person) -> void:
	# His speed is still the one from just before.
	var is_fatal := not _has_victim and _flat(person.velocity).length() > RUN_PACE
	_has_victim = _has_victim or is_fatal
	SlipShow.start(person, center(), false, is_fatal)
	if _announced or is_fatal: # a death has its own report
		return
	_announced = true
	get_tree().call_group("office_hud", "announce", Texts.pick("SUDS_SLIP", {"name": person.display_name}))
	# The player wants to see this, but only if he is there.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.global_position.distance_to(person.global_position) < 12.0 \
			and OfficeRoom.at(get_tree(), player.global_position) == OfficeRoom.at(get_tree(), person.global_position):
		get_tree().call_group("camera_rig", "watch", person.global_position, 1.2)
