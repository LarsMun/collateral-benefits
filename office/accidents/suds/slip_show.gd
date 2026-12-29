class_name SlipShow
extends Node3D
## The show when someone slips: spinning on his back, stars, standing up and
## a fist at the floor. Whoever he hits while sliding goes down too. Only deadly
## for whoever was running: he does not get up again.
## For whoever dies or is taken over by something else, it stops right away.

const WHISTLE := preload("res://office/accidents/suds/whistle.wav")
const PINS := preload("res://office/accidents/suds/pins.wav")

## This close he takes someone with him.
const PIN_REACH := 0.75
const SPIN_SPEED := 11.0
const SPIN_FROM := 0.28
const SETTLE_TIME := 0.4
## Room a lying body needs in front of and behind itself.
const LYING_REACH := 1.0
const STARS := 5
const CAUSE := &"suds"

var _person: Person
var _blame: Vector3
var _was_hit: bool = false
var _is_fatal: bool = false
var _time: float = 0.0
var _spin: float = 1.0
var _settle_left: float = -1.0
var _settle_from: float = 0.0
var _settle_to: float = 0.0
var _fist_left: float = -1.0
var _stars: Array[MeshInstance3D] = []

static var _star_mesh: ArrayMesh


## `blame` is the spot he will look at angrily later.
static func start(person: Person, blame: Vector3, was_hit: bool = false, is_fatal: bool = false) -> SlipShow:
	var show := SlipShow.new()
	show.name = "SlipShow"
	show._person = person
	show._blame = blame
	show._was_hit = was_hit
	show._is_fatal = is_fatal
	person.add_child(show)
	return show


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	SudsClips.library(_person.look.appearance.model)
	_spin = 1.0 if randf() < 0.5 else -1.0
	_person.face(NAN)
	for i in STARS:
		var star := MeshInstance3D.new()
		star.mesh = _star()
		star.visible = false
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(star)
		_stars.append(star)
	if not _was_hit:
		_play(WHISTLE, -6.0)


func _physics_process(delta: float) -> void:
	_time += delta
	if _person.health.is_dead:
		queue_free()
		return
	if _fist_left >= 0.0:
		_shake_fist(delta)
		return
	if _is_fatal and not _person.is_slipping() and not _person.controller is Accident:
		_land_badly()
		return
	if _person.look.action != CharacterLook.Action.SLIP:
		_get_angry()
		return
	if _person.is_slipping():
		_hit_others()
	_turn(delta)


func _process(_delta: float) -> void:
	var lies := _time > 0.55 and _time < 2.2 and _person.look.action == CharacterLook.Action.SLIP
	var head := _person.look.bone_position("Head") + Vector3.UP * 0.32
	for i in _stars.size():
		_stars[i].visible = lies and _person.look.visible
		var angle := _time * 5.0 + TAU * i / _stars.size()
		_stars[i].global_position = head + Vector3(cos(angle) * 0.36, 0.05 * sin(angle * 2.0), sin(angle) * 0.36)
		_stars[i].scale = Vector3.ONE * smoothstep(0.55, 0.75, _time) * smoothstep(2.2, 2.0, _time)


# --- Sliding ---

## Slipped at full speed: his head arrives first.
func _land_badly() -> void:
	var head := _person.look.bone_position("Head")
	Sfx.play(_person, &"impact", head, 0.0)
	get_tree().call_group("camera_rig", "shake", 0.12)
	_person.health.take_damage(INF, CAUSE)
	_person.look.go_limp(_person.velocity * 0.4, head)
	queue_free()


## Spins around and comes to a stop in such a way that he does not lie in a wall.
func _turn(delta: float) -> void:
	if _settle_left > 0.0:
		_settle_left -= delta
		var part := clampf(1.0 - _settle_left / SETTLE_TIME, 0.0, 1.0)
		_person.rotation.y = lerpf(_settle_from, _settle_to, 1.0 - pow(1.0 - part, 2.0))
	elif _settle_left == -1.0 and _time > SPIN_FROM:
		_person.rotation.y += _spin * SPIN_SPEED * delta
		if not _person.is_slipping() or _person.is_on_wall():
			_settle_left = SETTLE_TIME
			_settle_from = _person.rotation.y
			_settle_to = _free_angle(_settle_from + _spin * 0.9)


## The first angle at which head and feet are clear.
func _free_angle(from: float) -> float:
	for i in 13:
		var angle := from + _spin * i * PI / 12.0
		if _has_room(angle):
			return angle
	return from


func _has_room(angle: float) -> bool:
	var middle := _person.global_position + Vector3.UP * 0.25
	var along := Vector3.BACK.rotated(Vector3.UP, angle) * LYING_REACH
	for end: Vector3 in [along, -along]:
		var ray := PhysicsRayQueryParameters3D.create(middle, middle + end, _person.collision_mask)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return false
	return true


## Bowling. Whoever is sitting or is in the middle of an accident stays out of the way.
func _hit_others() -> void:
	for other: Person in get_tree().get_nodes_in_group("people").filter(_is_pin):
		var push := _person.velocity
		push.y = 0.0
		if push.length() < 1.0 or push.dot(other.global_position - _person.global_position) < 0.0:
			continue
		# He goes the same way, a bit to the side.
		other.velocity = push.rotated(Vector3.UP, randf_range(-0.35, 0.35))
		other.slip()
		SlipShow.start(other, _person.global_position, true)
		_play(PINS, 0.0)
		get_tree().call_group("camera_rig", "shake", 0.08)


func _is_pin(node: Node) -> bool:
	var other := node as Person
	if other == null or other == _person or other.health.is_dead or other.is_seated \
			or other.is_changing_seat() or other.is_slipping() \
			or other.look.action == CharacterLook.Action.SLIP or other.controller is Accident:
		return false
	return other.global_position.distance_to(_person.global_position) < PIN_REACH


# --- Standing up ---

## Only if nothing else is going on with him.
func _get_angry() -> void:
	var is_free := _person.controller == null or _person.controller is Routine
	var is_up := _person.look.action in [CharacterLook.Action.IDLE, CharacterLook.Action.WALK]
	if not is_free or not is_up or _person.is_seated:
		queue_free()
		return
	_fist_left = SudsClips.FIST_TIME
	# While this action is running, the routine keeps waiting.
	_person.look.play(CharacterLook.Action.INTERACT)
	SudsClips.play(_person.look, SudsClips.FIST)
	Speech.say(_person, Texts.pick("SLIP_BOWLED" if _was_hit else "SLIP_LINE"), 2.4)


func _shake_fist(delta: float) -> void:
	_fist_left -= delta
	var offset := _blame - _person.global_position
	_person.rotation.y = rotate_toward(_person.rotation.y, atan2(-offset.x, -offset.z), 9.0 * delta)
	if _fist_left < 0.0 or _person.look.action != CharacterLook.Action.INTERACT:
		if _person.look.action == CharacterLook.Action.INTERACT:
			_person.look.play(CharacterLook.Action.IDLE)
		queue_free()


# --- Helpers ---

func _play(stream: AudioStream, volume_db: float) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = randf_range(0.92, 1.1)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	_person.add_child(speaker)
	speaker.play()


static func _star() -> ArrayMesh:
	if _star_mesh != null:
		return _star_mesh
	var points: PackedVector3Array = []
	for i in 10:
		var ends: Array[Vector3] = []
		for step: int in [i, i + 1]:
			var reach := 0.085 if step % 2 == 0 else 0.036
			ends.append(Vector3(sin(step * TAU / 10.0), cos(step * TAU / 10.0), 0.0) * reach)
		points.append_array([Vector3.ZERO, ends[0], ends[1]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	_star_mesh = ArrayMesh.new()
	_star_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.82, 0.25)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	_star_mesh.surface_set_material(0, material)
	return _star_mesh
