class_name PoseRig
extends RefCounted
## Computes poses for the skeleton and writes them out as an Animation.
##
## Works in metres in the space of CharacterLook: floor at y = 0, facing
## -Z, right is +X. Tilt around X: positive is backwards, negative forwards.

const SPINE: PackedStringArray = ["Abdomen", "Torso", "Chest"]
const TORSO: PackedStringArray = [
	"Hips", "Abdomen", "Torso", "Chest", "Neck", "Head", "Shoulder.L", "Shoulder.R",
]

## Rest pose (T-pose) per bone.
var rest: Array[Transform3D] = []

var _names: Dictionary = {}
var _parents: PackedInt32Array = []
var _rest_local: Array[Transform3D] = []
var _local: Array[Transform3D] = []
var _to_model: Basis
var _tracks: Dictionary = {}
## Metres per unit of the skeleton.
var _unit: float


## `placement` brings the skeleton into the space of CharacterLook.
func _init(skeleton: Skeleton3D, placement: Transform3D) -> void:
	_unit = placement.basis.get_scale().x
	_to_model = placement.basis.orthonormalized()
	for i in skeleton.get_bone_count():
		_names[skeleton.get_bone_name(i)] = i
		_parents.append(skeleton.get_bone_parent(i))
		var pose := skeleton.get_bone_global_rest(i)
		rest.append(Transform3D(_to_model * pose.basis.orthonormalized(), placement * pose.origin))
	for i in rest.size():
		_rest_local.append(rest[i] if _parents[i] < 0 else rest[_parents[i]].affine_inverse() * rest[i])
	_local = _rest_local.duplicate()


func bone(bone_name: String) -> int:
	return _names[bone_name]


## Takes over the pose of an existing animation.
func sample(animation: Animation, time: float) -> void:
	_local = _rest_local.duplicate()
	for track in animation.get_track_count():
		var index := _bone_of(animation, track)
		if index < 0:
			continue
		match animation.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				_local[index].origin = _axes(index) * animation.position_track_interpolate(track, time) * _unit
			Animation.TYPE_ROTATION_3D:
				var size := _local[index].basis.get_scale()
				var turned := _axes(index) * Basis(animation.rotation_track_interpolate(track, time))
				_local[index].basis = turned.scaled_local(size)
			Animation.TYPE_SCALE_3D:
				var size := animation.scale_track_interpolate(track, time)
				_local[index].basis = _local[index].basis.orthonormalized().scaled_local(size)


func pose_of(index: int) -> Transform3D:
	var result := _local[index]
	var parent := _parents[index]
	while parent >= 0:
		result = _local[parent] * result
		parent = _parents[parent]
	return result


func set_pose(index: int, pose: Transform3D) -> void:
	var parent := _parents[index]
	_local[index] = pose if parent < 0 else pose_of(parent).affine_inverse() * pose


## How the bone has moved relative to the rest pose.
func moved(bone_name: String) -> Transform3D:
	return pose_of(bone(bone_name)) * rest[bone(bone_name)].affine_inverse()


## Rotates a bone around the axes of the model, keeping its position.
func turn(bone_name: String, degrees: Vector3) -> void:
	var pose := pose_of(bone(bone_name))
	pose.basis = _euler(degrees) * pose.basis
	set_pose(bone(bone_name), pose)


## Puts the torso in the rest pose, with the centre of the hip joints at `hips`.
func place_body(hips: Vector3, degrees: Vector3) -> void:
	var index := bone("Body")
	var tilt := _euler(degrees)
	var joints := (rest[bone("UpperLeg.L")].origin + rest[bone("UpperLeg.R")].origin) / 2.0
	set_pose(index, Transform3D(tilt * rest[index].basis, hips + tilt * (rest[index].origin - joints)))
	for bone_name in TORSO:
		_local[bone(bone_name)] = _rest_local[bone(bone_name)]


func bend_spine(degrees: Vector3) -> void:
	for bone_name in SPINE:
		turn(bone_name, degrees / SPINE.size())


## Puts the ankle at a point. In the skeleton the foot is separate from the leg.
func place_foot(side: String, ankle: Vector3, knee_direction: Vector3, degrees: Vector3) -> void:
	_local[bone("UpperLeg." + side)] = _rest_local[bone("UpperLeg." + side)]
	var end := _reach("UpperLeg." + side, "LowerLeg." + side, "LowerLeg.%s_end" % side,
			ankle, knee_direction, Vector3.FORWARD)
	var foot := bone("Foot." + side)
	set_pose(foot, Transform3D(_euler(degrees) * rest[foot].basis, end))


## Puts the wrist at a point. `fingers` is where the fingers point, `palm` where
## the palm faces. `weight` blends with the pose that was already there.
func place_hand(side: String, wrist: Vector3, elbow_direction: Vector3,
		fingers: Vector3, palm: Vector3, weight: float = 1.0) -> void:
	var chain: Array[int] = [bone("UpperArm." + side), bone("LowerArm." + side), bone("Wrist." + side)]
	var before: Array[Transform3D] = []
	for index in chain:
		before.append(_local[index])
	_reach("UpperArm." + side, "LowerArm." + side, "Wrist." + side,
			wrist, elbow_direction, Vector3.BACK)
	_local[chain[2]] = _rest_local[chain[2]]
	var outward := Vector3.RIGHT if side == "R" else Vector3.LEFT
	var pose := pose_of(chain[2])
	pose.basis = _frame(fingers, palm) * _frame(outward, Vector3.DOWN).inverse() * rest[chain[2]].basis
	set_pose(chain[2], pose)
	for i in chain.size():
		_local[chain[i]] = before[i].interpolate_with(_local[chain[i]], weight)


## Bends the fingers; 0 is straight, 1 is a fist.
func curl_fingers(side: String, amount: float) -> void:
	for finger: String in ["Index", "Middle", "Ring", "Pinky"]:
		for joint in range(2, 5):
			_curl("%s%d.%s" % [finger, joint, side], 1.35 * amount)
	for joint in range(2, 4):
		_curl("Thumb%d.%s" % [joint, side], 0.5 * amount)


## Creates tracks for the same bones as `template`, so that transitions match.
func start_animation(template: Animation, length: float, loops: bool) -> Animation:
	var result := Animation.new()
	result.length = length
	result.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	for track in template.get_track_count():
		var added := result.add_track(template.track_get_type(track))
		result.track_set_path(added, template.track_get_path(track))
	return result


## Records the current pose at a point in time.
func write_key(animation: Animation, time: float) -> void:
	for track in animation.get_track_count():
		var index := _bone_of(animation, track)
		if index < 0:
			continue
		var pose := _local[index]
		match animation.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				animation.position_track_insert_key(track, time, _axes(index).inverse() * pose.origin / _unit)
			Animation.TYPE_ROTATION_3D:
				var turned := _axes(index).inverse() * pose.basis.orthonormalized()
				animation.rotation_track_insert_key(track, time, turned.get_rotation_quaternion())
			Animation.TYPE_SCALE_3D:
				animation.scale_track_insert_key(track, time, pose.basis.get_scale())


## Bends two bones so that the end lands on the target. Returns the real
## end point: too far away becomes a straight leg or straight arm.
func _reach(upper_name: String, lower_name: String, end_name: String, target: Vector3,
		bend: Vector3, rest_bend: Vector3) -> Vector3:
	var upper := bone(upper_name)
	var lower := bone(lower_name)
	var rest_upper := rest[lower].origin - rest[upper].origin
	var rest_lower := rest[bone(end_name)].origin - rest[lower].origin
	var a := rest_upper.length()
	var b := rest_lower.length()

	var start := pose_of(upper).origin
	var offset := target - start
	var distance := clampf(offset.length(), absf(a - b) + 0.01, a + b - 0.002)
	var direction := offset.normalized()
	var side := (bend - direction * bend.dot(direction)).normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var joint := start + direction * along + side * sqrt(maxf(a * a - along * along, 0.0))
	var end := start + direction * distance

	# The hinge axis stays the same for both bones; that way a leg does not flip
	# when the thigh points exactly towards the knee.
	var hinge := side.cross(direction)
	var rest_hinge := rest_bend.cross(rest_upper + rest_lower)
	var upper_basis := _hinged(joint - start, hinge) * _hinged(rest_upper, rest_hinge).inverse() * rest[upper].basis
	set_pose(upper, Transform3D(upper_basis, start))
	var lower_basis := _hinged(end - joint, hinge) * _hinged(rest_lower, rest_hinge).inverse() * rest[lower].basis
	set_pose(lower, Transform3D(lower_basis, joint))
	return end


func _curl(bone_name: String, angle: float) -> void:
	var index := bone(bone_name)
	_local[index] = _rest_local[index] * Transform3D(Basis(Vector3.RIGHT, -angle), Vector3.ZERO)


## Bone of a track, or -1. Remembered per animation, because this is asked often.
func _bone_of(animation: Animation, track: int) -> int:
	if not _tracks.has(animation):
		var bones: PackedInt32Array = []
		for i in animation.get_track_count():
			bones.append(_names.get(String(animation.track_get_path(i).get_concatenated_subnames()), -1))
		_tracks[animation] = bones
	return _tracks[animation][track]


## Only a bone without a parent is in the axes of the skeleton itself.
func _axes(index: int) -> Basis:
	return Basis.IDENTITY if _parents[index] >= 0 else _to_model


## Basis with X along `along` and Z as far as possible towards `toward`.
static func _frame(along: Vector3, toward: Vector3) -> Basis:
	var x := along.normalized()
	var z := toward - x * toward.dot(x)
	if z.length_squared() < 0.0001:
		z = x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT)
	z = z.normalized()
	return Basis(x, z.cross(x), z)


## Basis with X along `along` and Y as far as possible along the hinge axis.
static func _hinged(along: Vector3, hinge: Vector3) -> Basis:
	var x := along.normalized()
	var y := (hinge - x * hinge.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


static func _euler(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * (PI / 180.0))
