class_name CameraRig
extends Node3D
## Follows the target at a fixed isometric angle. Zoom: "Size" on the Camera3D.
## With an overview point the round starts zoomed out; as soon as the player does something
## (or after overview_time) the camera zooms in.

@export var target: Node3D
@export var follow_speed: float = 8.0
## This far the view moves along in the direction of the mouse.
@export var look_ahead: float = 0.0
## How far the view moves towards an event: 0 is not at all, 1 is all the way.
@export_range(0.0, 1.0, 0.05) var watch_weight: float = 0.7

@export_group("Overzicht bij start")
## Centre of the overview. Empty: no overview, close up at once.
@export var overview: Node3D
@export var overview_size: float = 14.0
@export var overview_time: float = 6.0
@export var zoom_time: float = 1.0

const SKIP_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"interact", &"attack", &"block", &"dodge",
]
const PUNCH_SPEED := 14.0
const SIDE_SPEED := 7.0

var _close_size: float
var _zoom: float = 1.0 # 0 = overview, 1 = close up
var _overview_left: float = 0.0
var _follow: Vector3
var _shake: float = 0.0
var _watch_point: Vector3
var _watch_left: float = 0.0
var _punch: float = 0.0
var _punch_amount: float = 0.0
var _punch_left: float = 0.0
var _side: float = 0.0
var _side_goal: float = 0.0

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	add_to_group("camera_rig")
	_add_listener()
	_close_size = _camera.size
	_follow = target.global_position
	if overview:
		_zoom = 0.0
		_overview_left = overview_time
	_place()


func _process(delta: float) -> void:
	# In slow motion the camera just keeps moving.
	delta /= maxf(Engine.time_scale, 0.01)
	if _overview_left > 0.0:
		_overview_left -= delta
		# New key presses count; a key you were still holding does not.
		for action in SKIP_ACTIONS:
			if Input.is_action_just_pressed(action):
				_overview_left = 0.0
	else:
		_zoom = move_toward(_zoom, 1.0, delta / zoom_time)

	var goal := target.get_global_transform_interpolated().origin
	if _watch_left > 0.0:
		_watch_left -= delta
		goal = goal.lerp(_watch_point, watch_weight)
	else:
		# If a screen is open on the right, the mouse steers that and not the view.
		goal += _mouse_offset() * (1.0 - smoothstep(0.0, 0.2, _side))
	_follow = _follow.lerp(goal, 1.0 - exp(-follow_speed * delta))
	_shake = move_toward(_shake, 0.0, delta)
	_punch_left -= delta
	_punch = lerpf(_punch, _punch_amount if _punch_left > 0.0 else 0.0, 1.0 - exp(-PUNCH_SPEED * delta))
	_side = lerpf(_side, _side_goal, 1.0 - exp(-SIDE_SPEED * delta))
	_place()


## The camera hangs far away; so listen at the place you are looking at.
func _add_listener() -> void:
	var listener := AudioListener3D.new()
	add_child(listener)
	listener.global_basis = _camera.global_basis
	listener.make_current()


## Makes the view shake briefly, for example on a blow.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Briefly looks at something happening elsewhere. Keep calling this to follow.
func watch(point: Vector3, time: float) -> void:
	_watch_point = Vector3(point.x, 0.0, point.z)
	_watch_left = maxf(_watch_left, time)


## Zooms in briefly: 0.15 is 15 percent closer.
func punch(amount: float, time: float) -> void:
	_punch_amount = amount
	_punch_left = time


## This much of the screen is covered on the right, for example 0.5 for a clipboard on
## the right half. The view shifts until the player is in the middle of the rest.
func set_side_offset(fraction: float) -> void:
	_side_goal = clampf(fraction, 0.0, 0.9)


## True while the whole level is in view, just before zooming in.
func in_overview() -> bool:
	return _overview_left > 0.0


func _place() -> void:
	var weight := smoothstep(0.0, 1.0, _zoom)
	global_position = _follow
	_camera.size = _close_size
	if overview:
		global_position = overview.global_position.lerp(_follow, weight)
		_camera.size = lerpf(overview_size, _close_size, weight)
	_camera.size *= 1.0 - _punch
	_camera.h_offset = randf_range(-1.0, 1.0) * _shake + _side_shift()
	_camera.v_offset = randf_range(-1.0, 1.0) * _shake


func _side_shift() -> float:
	if _side < 0.001:
		return 0.0
	var view := get_viewport().get_visible_rect().size
	return _side / 2.0 * _camera.size * view.x / view.y


func _mouse_offset() -> Vector3:
	if look_ahead == 0.0:
		return Vector3.ZERO
	var half := get_viewport().get_visible_rect().size / 2.0
	var mouse := ((get_viewport().get_mouse_position() - half) / half.y).limit_length(1.0)
	return Vector3(mouse.x, 0.0, mouse.y).rotated(
			Vector3.UP, _camera.global_rotation.y) * look_ahead
