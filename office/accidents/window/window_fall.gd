class_name WindowFall
extends Node3D
## One fall out of the window: outwards, hanging for a moment, looking, waving, gone. Only
## the look goes outside; the person himself stays at the window until he
## is out of view. That way RoomView keeps showing him and whoever sees it gets a fright.

## He is out of view and lies at `BELOW`.
signal finished

const FLY_TIME := 0.62
const GRAVITY := 15.0
## Only this long after the start of the fall do we hear him land.
const LANDING_DELAY := 3.3
const SMASH_AT := 1.15
const GONE_AT := 1.3
## How far outside he hangs and where his middle can then be seen in the opening.
const DISTANCE := 0.95
const SEEN_AT := 1.42
const HALF_HEIGHT := 0.88
## Far below the building: out of view, and behind the floor for whoever looks for the dead.
const BELOW := 200.0

const SCREAM := preload("res://office/accidents/window/scream_fall.wav")
const SMASH := preload("res://office/accidents/window/smash_far.wav")
const LANDING := preload("res://office/accidents/window/landing.wav")

var _person: Person
var _frame: Transform3D
var _time: float = 0.0
var _clip_start: float = 0.0
var _with_window: bool = false
var _from: Transform3D
var _hover: Transform3D
var _is_out: bool = false


## `leaning`: he was already leaning against the window and takes it with him. Otherwise he slides through.
static func start(parent: Node, person: Person, frame: Transform3D, leaning: bool, with_window: bool) -> WindowFall:
	var fall := WindowFall.new()
	fall._person = person
	fall._frame = frame
	fall._with_window = with_window
	fall._clip_start = 0.0 if leaning else WindowClips.OUT_FLAT
	parent.add_child(fall)
	return fall


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_from = _person.look.global_transform.orthonormalized()
	_hover = _hover_place()
	OutsideLook.apply(_person.look, _frame)
	# Only after the blow, because dying sets a pose itself.
	_play_clip.call_deferred()


func _play_clip() -> void:
	WindowClips.play(_person.look, WindowClips.OUT, 0.06, _clip_start)


## This way he hangs in view exactly in the middle of the opening, facing the camera.
func _hover_place() -> Transform3D:
	var to_camera := Vector3.ONE.normalized()
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_basis.z.dot(_frame.basis.z) > 0.2:
		to_camera = camera.global_basis.z
	var place := _frame * Vector3(0.0, SEEN_AT, 0.0) - to_camera * (DISTANCE / to_camera.dot(_frame.basis.z))
	place.y -= HALF_HEIGHT
	return Transform3D(Basis(Vector3.UP, atan2(-to_camera.x, -to_camera.z)), place)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_person):
		queue_free()
		return
	var before := _time
	_time += delta
	if not _is_out:
		_move()
	var drop := WindowClips.OUT_DROP - _clip_start
	if _with_window and _passes(before, SMASH_AT):
		_play(SMASH, -5.0)
	if _passes(before, drop):
		_play(SCREAM, 3.0)
	if _passes(before, drop + GONE_AT):
		_vanish()
	if _passes(before, drop + LANDING_DELAY):
		_play(LANDING, -5.0)
		get_tree().call_group("camera_rig", "shake", 0.05)


func _passes(before: float, moment: float) -> bool:
	return before < moment and _time >= moment


func _move() -> void:
	var progress := minf(_time / FLY_TIME, 1.0)
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	var place := _from.interpolate_with(_hover, eased)
	# A little arc, so he goes over the windowsill.
	place.origin.y += 0.4 * sin(PI * minf(eased * 1.25, 1.0)) * float(progress < 1.0)
	if progress >= 1.0:
		place.origin.y += 0.02 * sin(_time * 5.0)
	var dropped := _time - (WindowClips.OUT_DROP - _clip_start)
	if dropped > 0.0:
		place.origin.y -= 0.5 * GRAVITY * dropped * dropped
	_person.look.global_transform = place


## Gone, but not removed: the dossier and the rest still know him.
func _vanish() -> void:
	_is_out = true
	_person.look.transform = Transform3D.IDENTITY
	_person.global_position = _hover.origin + Vector3.DOWN * BELOW
	_person.reset_physics_interpolation()
	_person.hide()
	finished.emit()


func _play(stream: AudioStream, volume_db: float) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.global_position = _frame * Vector3(0, 1.0, 0)
	speaker.play()
