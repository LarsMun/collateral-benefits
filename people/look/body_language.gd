class_name BodyLanguage
extends SkeletonModifier3D
## Kleine verschillen bovenop de lopende animatie: ieders eigen houding, af en toe
## een gebaar, en de ruk van een klap. Alleen voor het oog: bone_position en
## ongevallen rekenen met de animatie zelf.

const SPINE: PackedStringArray = ["Abdomen", "Torso", "Chest"]
const GESTURE_BLEND := 0.3
## Seconden tussen twee gebaren, staand of zittend en aan het typen.
const PAUSE := Vector2(6.0, 20.0)
const PAUSE_TYPING := Vector2(14.0, 40.0)

var look: CharacterLook

var _rng := RandomNumberGenerator.new()
## Vaste houding in graden: romp, hoofd.
var _spine: Vector3
var _head: Vector3
var _sway: float
var _time: float
var _calm: float = 1.0
## De ruk: hoek (graden, assen van het personage) en snelheid, voor romp en hoofd.
var _jerk: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _jerk_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _gesture: Animation
var _gesture_time: float
var _gesture_speed: float
var _gesture_action: CharacterLook.Action
var _pause: float
var _bones: Dictionary[String, int] = {}
var _tracks: Dictionary[Animation, Dictionary] = {}


func _init() -> void:
	_rng.randomize()
	_spine = Vector3(_rng.randf_range(-3.5, 2.5), _rng.randf_range(-3, 3), _rng.randf_range(-1.8, 1.8))
	_head = Vector3(_rng.randf_range(-5, 4), _rng.randf_range(-5, 5), _rng.randf_range(-4, 4))
	_sway = _rng.randf_range(0.5, 0.9)
	_time = _rng.randf_range(0.0, 50.0)
	_pause = _rng.randf_range(1.0, PAUSE.y)


## `direction` is vlak, in de wereld. Kracht 1 is een gewone klap.
func jerk(direction: Vector3, strength: float) -> void:
	var local := look.global_basis.orthonormalized().inverse() * direction
	local.y = 0.0
	local = local.normalized() if local.length() > 0.01 else Vector3.BACK
	local = local.rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35))
	var tilt := Vector3(local.z, _rng.randf_range(-0.7, 0.7), -local.x)
	var force := clampf(strength, 0.0, 3.0) * _rng.randf_range(0.8, 1.25)
	_jerk_speed[0] += tilt * 330.0 * force
	# Het hoofd blijft eerst achter en slaat dan door.
	_jerk[1] -= tilt * 7.0 * force
	_jerk_speed[1] += tilt * 520.0 * force
	_gesture = null


func is_gesturing() -> bool:
	return _gesture != null


## Begint nu een gebaar, als hij daar ruimte voor heeft.
func gesture() -> bool:
	if not _may_gesture():
		return false
	var clips := GestureClips.IDS
	_gesture = OfficeClips.library(look.appearance.model).get_animation(clips[_rng.randi() % clips.size()])
	_gesture_time = 0.0
	_gesture_speed = _rng.randf_range(0.8, 1.25)
	_gesture_action = look.action
	return true


func _process_modification_with_delta(delta: float) -> void:
	_time += delta
	_spring(delta)
	if not look.is_visible_in_tree():
		return
	# Speelt een ongeval zijn eigen gebaren, dan houdt deze zich in.
	var alone := look.action != CharacterLook.Action.DEAD and not look.is_busy() and not _has_company()
	_calm = move_toward(_calm, 1.0 if alone else 0.0, delta * 5.0)
	_run_gesture(delta)
	var breath := sin(_time * _sway * 1.7) * 0.8
	var spine := (_spine + Vector3(breath, 1.5 * sin(_time * _sway * 0.43), 0)) * _calm + _jerk[0]
	var head := (_head + Vector3(1.5 * sin(_time * _sway * 0.61), 4.0 * sin(_time * _sway * 0.37), 0)) * _calm + _jerk[1]
	if spine.length_squared() > 0.01:
		for bone_name in SPINE:
			_turn(bone_name, spine / SPINE.size())
	if head.length_squared() > 0.01:
		_turn("Neck", head * 0.4)
		_turn("Head", head * 0.6)


func _spring(delta: float) -> void:
	const STIFFNESS: Array[float] = [170.0, 260.0]
	const DAMPING: Array[float] = [13.0, 12.0]
	const LIMIT: Array[float] = [38.0, 50.0]
	var step := minf(delta, 0.05) / 2.0
	for round_ in 2:
		for i in 2:
			_jerk_speed[i] -= (_jerk[i] * STIFFNESS[i] + _jerk_speed[i] * DAMPING[i]) * step
			_jerk[i] = (_jerk[i] + _jerk_speed[i] * step).limit_length(LIMIT[i])


func _run_gesture(delta: float) -> void:
	if _gesture == null:
		_pause -= delta
		if _pause <= 0.0:
			var range_ := PAUSE_TYPING if look.action == CharacterLook.Action.TYPE else PAUSE
			_pause = _rng.randf_range(range_.x, range_.y)
			gesture()
		return
	if not _may_gesture() or look.action != _gesture_action:
		# Snel maar niet schokkerig terug.
		_gesture_time = maxf(_gesture_time, _gesture.length - GESTURE_BLEND)
	_gesture_time += delta * _gesture_speed
	if _gesture_time >= _gesture.length:
		_gesture = null
		return
	var weight := smoothstep(0.0, GESTURE_BLEND, _gesture_time) \
			* smoothstep(0.0, GESTURE_BLEND, _gesture.length - _gesture_time)
	var skeleton := get_skeleton()
	for bone: int in _tracks_of(_gesture):
		var goal := _gesture.rotation_track_interpolate(_tracks[_gesture][bone], _gesture_time)
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(goal, weight))


func _may_gesture() -> bool:
	if look.appearance.has_clipboard or _calm < 0.9:
		return false
	var clip: StringName = look._player.current_animation
	return look.action in [CharacterLook.Action.IDLE, CharacterLook.Action.SIT, CharacterLook.Action.TYPE] \
			and clip == CharacterLook.CLIPS[look.action]


func _has_company() -> bool:
	for child in get_skeleton().get_children():
		if child is SkeletonModifier3D and child != self and (child as SkeletonModifier3D).active:
			return true
	return false


## Sporen van armen, vingers en hoofd; de rest blijft van de lopende animatie.
func _tracks_of(animation: Animation) -> Dictionary:
	if not _tracks.has(animation):
		var found := {}
		for track in animation.get_track_count():
			if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var bone_name := String(animation.track_get_path(track).get_concatenated_subnames())
			var is_body := bone_name.begins_with("Upper") and bone_name.contains("Leg") or bone_name.contains("LowerLeg") \
					or bone_name.contains("Foot") or bone_name in ["Root", "Body", "Hips"] or bone_name.contains("Toe")
			var bone := get_skeleton().find_bone(bone_name)
			if bone >= 0 and not is_body:
				found[bone] = track
		_tracks[animation] = found
	return _tracks[animation]


## Draait een bot om de assen van het personage (kijkrichting -Z), in graden.
func _turn(bone_name: String, degrees: Vector3) -> void:
	var skeleton := get_skeleton()
	if not _bones.has(bone_name):
		_bones[bone_name] = skeleton.find_bone(bone_name)
	var bone := _bones[bone_name]
	var axes := (skeleton.global_basis.inverse() * look.global_basis).orthonormalized()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = axes * Basis.from_euler(degrees * (PI / 180.0)) * axes.inverse() * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
