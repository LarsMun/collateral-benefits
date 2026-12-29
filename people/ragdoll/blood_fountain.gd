class_name BloodFountain
extends Node
## Blood in spurts from a bone, weaker with every heartbeat. Continues while he falls.

var look: CharacterLook
var bone: String
## Direction in the axes of the rest pose.
var out: Vector3
var beats: int = 6
var amount: float = 0.2

var _done: int = 0
var _wait: float = 0.0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if _done >= beats:
		queue_free()
		return
	_wait = randf_range(0.09, 0.2)
	var skeleton := look._skeleton
	var index := skeleton.find_bone(bone)
	var turn := (skeleton.global_basis * skeleton.get_bone_global_pose(index).basis).orthonormalized() \
			* (CharacterParts.placement(look.appearance.model).basis * skeleton.get_bone_global_rest(index).basis).orthonormalized().inverse()
	Gore.spray(look, look.bone_position(bone) + turn * out.normalized() * 0.06, turn * out,
			amount * (1.0 - _done / float(beats)))
	_done += 1
