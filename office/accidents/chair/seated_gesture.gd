class_name SeatedGesture
extends SkeletonModifier3D
## Kleine gebaren bovenop de zithouding: omlaag kijken, schouders ophalen en
## spartelen. Elk gebaar heeft een gewicht van 0 tot 1.

var notice: float = 0.0
var shrug: float = 0.0
var flail: float = 0.0

var _look: CharacterLook
var _time: float = 0.0


static func attach_to(look: CharacterLook) -> SeatedGesture:
	var skeletons := look.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var gesture := SeatedGesture.new()
	gesture._look = look
	skeletons[0].add_child(gesture)
	return gesture


func _process_modification_with_delta(delta: float) -> void:
	_time += delta
	if notice > 0.0:
		_turn("Chest", Vector3(-10, 0, 0) * notice)
		_turn("Neck", Vector3(-18, 16, 0) * notice)
		_turn("Head", Vector3(-20, 20, 0) * notice)
	if shrug > 0.0:
		_turn("Neck", Vector3(0, 0, 14) * shrug)
		_turn("Head", Vector3(6, 0, 10) * shrug)
	for side: float in [-1.0, 1.0]:
		var end := ".L" if side < 0.0 else ".R"
		if shrug > 0.0:
			_turn("Shoulder" + end, Vector3(0, 0, 32.0 * side) * shrug)
			_turn("UpperArm" + end, Vector3(12, 0, 22.0 * side) * shrug)
			_turn("LowerArm" + end, Vector3(40, -58.0 * side, 0) * shrug)
		if flail > 0.0:
			var swing := sin(_time * 26.0 + side)
			_turn("UpperArm" + end, Vector3(125.0 + 18.0 * swing, 0, 22.0 * side) * flail)
			_turn("LowerArm" + end, Vector3(35.0 + 25.0 * swing, 0, 0) * flail)
			_turn("UpperLeg" + end, Vector3(-22.0 + 26.0 * swing * side, 0, 10.0 * side) * flail)
			_turn("LowerLeg" + end, Vector3(24.0 * swing * side, 0, 0) * flail)


## Draait een bot om de assen van het personage (kijkrichting -Z), in graden.
func _turn(bone_name: String, degrees: Vector3) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var axes := (skeleton.global_basis.inverse() * _look.global_basis).orthonormalized()
	var turn := axes * Basis.from_euler(degrees * (PI / 180.0)) * axes.inverse()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = turn * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
