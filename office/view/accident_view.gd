class_name AccidentView
extends Node
## Watches along when an accident happens nearby: the view slides there, and at
## the blow a moment of slow motion, a jolt and a bit closer. Put one in the
## level; it finds CameraRig and RoomView via their groups.

## Empty: the first in the group "player".
@export var target: Node3D
## Further away the view only watches along if it happens in the same room.
@export var reach: float = 12.0
## Speed of the game during the blow.
@export_range(0.05, 1.0, 0.05) var slow_scale: float = 0.25
## How long that lasts, in real seconds.
@export var slow_time: float = 0.25
@export var shake_amount: float = 0.22
@export var zoom_amount: float = 0.15
## This long the view stays after a blow or a near-accident.
@export var linger_time: float = 4.5
@export var near_miss_time: float = 0.8

## How long each call to camera and RoomView holds; it is repeated all the time.
const PULSE := 0.15

var _accident: Accident
var _point: Vector3
## INF while the accident is still going on.
var _watch_left: float = 0.0
var _slow_left: float = 0.0
var _is_slow: bool = false


func _ready() -> void:
	# Even when the game is paused, the slow motion has to run out.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.accident_phase_changed.connect(_on_phase_changed)
	Events.accident_struck.connect(_on_struck)


func _exit_tree() -> void:
	_stop_slow_motion()


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)
	_slow_left -= delta
	if _slow_left <= 0.0:
		_stop_slow_motion()
	if _watch_left <= 0.0:
		return
	_watch_left -= delta
	if is_inf(_watch_left):
		if not is_instance_valid(_accident) or not _accident.is_inside_tree():
			_watch_left = 0.0
			return
		_point = _accident.global_position
	get_tree().call_group("camera_rig", "watch", _point, PULSE)
	get_tree().call_group("room_view", "reveal", _point, PULSE)


func is_watching() -> bool:
	return _watch_left > 0.0


## Does the player see this happen? Same room (the corridor counts), or close by.
func in_reach(point: Vector3) -> bool:
	if target == null:
		target = get_tree().get_first_node_in_group("player")
	if target == null:
		return false
	var offset := point - target.global_position
	return Vector2(offset.x, offset.z).length() <= reach \
			or OfficeRoom.at(get_tree(), point) == OfficeRoom.at(get_tree(), target.global_position)


func _on_phase_changed(accident: Accident, phase: Accident.Phase) -> void:
	if phase == Accident.Phase.BUILDUP:
		if in_reach(accident.global_position):
			_accident = accident
			_watch_left = INF
	elif accident == _accident and is_inf(_watch_left):
		match phase:
			Accident.Phase.NEAR_MISS:
				_watch_left = near_miss_time
			Accident.Phase.ARMED, Accident.Phase.IDLE, Accident.Phase.DONE:
				_watch_left = PULSE


func _on_struck(accident: Accident, victims: Array[Node3D]) -> void:
	var point := accident.global_position
	if not victims.is_empty() and is_instance_valid(victims[0]):
		point = victims[0].global_position
	if not in_reach(point):
		return
	_accident = accident
	_point = point
	_watch_left = linger_time
	get_tree().call_group("camera_rig", "shake", shake_amount)
	get_tree().call_group("camera_rig", "punch", zoom_amount, linger_time * 0.6)
	Engine.time_scale = slow_scale
	_slow_left = slow_time
	_is_slow = true


func _stop_slow_motion() -> void:
	if _is_slow:
		_is_slow = false
		Engine.time_scale = 1.0
