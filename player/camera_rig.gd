class_name CameraRig
extends Node3D
## Volgt het doel met een vaste isometrische hoek. Zoom: "Size" op de Camera3D.
## Met een overzichtspunt begint de ronde uitgezoomd; zodra de speler iets doet
## (of na overview_time) zoomt de camera in.

@export var target: Node3D
@export var follow_speed: float = 8.0
## Zover schuift het beeld mee in de richting van de muis.
@export var look_ahead: float = 0.0
## Hoe ver het beeld naar een gebeurtenis toe schuift: 0 is niet, 1 is helemaal.
@export_range(0.0, 1.0, 0.05) var watch_weight: float = 0.7

@export_group("Overzicht bij start")
## Midden van het overzicht. Leeg: geen overzicht, meteen dichtbij.
@export var overview: Node3D
@export var overview_size: float = 14.0
@export var overview_time: float = 6.0
@export var zoom_time: float = 1.0

const SKIP_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"fire", &"interact", &"attack", &"block", &"dodge",
]
const PUNCH_SPEED := 14.0
const SIDE_SPEED := 7.0

var _close_size: float
var _zoom: float = 1.0 # 0 = overzicht, 1 = dichtbij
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
	# In slow motion beweegt de camera gewoon door.
	delta /= maxf(Engine.time_scale, 0.01)
	if _overview_left > 0.0:
		_overview_left -= delta
		# Nieuwe toetsaanslagen tellen; een toets die je nog vasthield niet.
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
		# Staat er rechts een scherm open, dan stuurt de muis dat en niet het beeld.
		goal += _mouse_offset() * (1.0 - smoothstep(0.0, 0.2, _side))
	_follow = _follow.lerp(goal, 1.0 - exp(-follow_speed * delta))
	_shake = move_toward(_shake, 0.0, delta)
	_punch_left -= delta
	_punch = lerpf(_punch, _punch_amount if _punch_left > 0.0 else 0.0, 1.0 - exp(-PUNCH_SPEED * delta))
	_side = lerpf(_side, _side_goal, 1.0 - exp(-SIDE_SPEED * delta))
	_place()


## De camera hangt ver weg; luister daarom op de plek waar je naar kijkt.
func _add_listener() -> void:
	var listener := AudioListener3D.new()
	add_child(listener)
	listener.global_basis = _camera.global_basis
	listener.make_current()


## Laat het beeld kort trillen, bijvoorbeeld bij een klap.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Kijkt even mee met iets dat elders gebeurt. Blijf dit aanroepen om te volgen.
func watch(point: Vector3, time: float) -> void:
	_watch_point = Vector3(point.x, 0.0, point.z)
	_watch_left = maxf(_watch_left, time)


## Zoomt kort in: 0.15 is 15 procent dichterbij.
func punch(amount: float, time: float) -> void:
	_punch_amount = amount
	_punch_left = time


## Zoveel van het scherm is rechts bedekt, bijvoorbeeld 0.5 voor een klembord op
## de rechterhelft. Het beeld schuift op tot de speler midden in de rest staat.
func set_side_offset(fraction: float) -> void:
	_side_goal = clampf(fraction, 0.0, 0.9)


## Waar zolang het hele level in beeld is, vlak voor het inzoomen.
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
