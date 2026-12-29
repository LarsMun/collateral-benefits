class_name BloatedLook
extends SkeletonModifier3D
## Makes someone swell up and change colour. Works after the animations and
## changes nothing about his clothes, so stop() puts everything back.

## From hip to chest: how many times wider with a full balloon.
const BELLY: Dictionary[StringName, float] = {
	&"Hips": 1.6, &"Abdomen": 2.9, &"Torso": 3.1, &"Chest": 1.7,
}
const LIMBS: Dictionary[StringName, float] = {
	&"UpperArm.L": 0.7, &"UpperArm.R": 0.7, &"UpperLeg.L": 0.75, &"UpperLeg.R": 0.75,
}
## These are attached to it, but should not grow along.
const KEPT: Array[StringName] = [&"Neck", &"Shoulder.L", &"Shoulder.R",
	&"LowerArm.L", &"LowerArm.R", &"LowerLeg.L", &"LowerLeg.R"]
## How opaque the colour is at its peak, for his face and for the rest.
const FACE_TINT := 0.62
const CLOTHES_TINT := 0.34

## 0 is normal, 1 is a balloon, something below 0 is an empty balloon.
var amount: float = 0.0
## 0 to 1: how badly he is discoloured.
var tint: float = 0.0
var color := Color.GREEN

var _look: CharacterLook
var _face := StandardMaterial3D.new()
var _clothes := StandardMaterial3D.new()
var _time: float = 0.0


static func attach_to(look: CharacterLook, sick_color: Color) -> BloatedLook:
	var result := BloatedLook.new()
	result.color = sick_color
	result._look = look
	look.find_children("*", "Skeleton3D", true, false)[0].add_child(result)
	return result


func _ready() -> void:
	for overlay in [_face, _clothes]:
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.albedo_color = Color(color, 0.0)
		overlay.roughness = 0.45
	var meshes := _meshes()
	for i in meshes.size():
		meshes[i].material_overlay = _face if i == 0 else _clothes # the head comes first


func stop() -> void:
	for mesh in _meshes():
		if mesh.material_overlay in [_face, _clothes]:
			mesh.material_overlay = null
	queue_free()


## Position of his mouth in the world, and where it points.
func mouth() -> Transform3D:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone("Head")
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var place := Transform3D(_look.global_basis.orthonormalized(), pose.origin)
	return place.translated(pose.basis.y.normalized() * 0.06)


func _process(delta: float) -> void:
	_time += delta
	# Waves back and forth between sick and even sicker.
	var sick := color
	sick.h = fposmod(color.h + 0.07 * sin(_time * 7.0), 1.0)
	_face.albedo_color = Color(sick, FACE_TINT * tint)
	_clothes.albedo_color = Color(sick, CLOTHES_TINT * tint)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or is_zero_approx(amount):
		return
	var kept: Dictionary[StringName, Basis] = {}
	for bone_name in KEPT:
		kept[bone_name] = skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).basis
	var parent_width := 1.0
	for bone_name in BELLY: # each attached to the previous one
		var width := maxf(1.0 + BELLY[bone_name] * amount, 0.5)
		_widen(bone_name, width / parent_width)
		parent_width = width
	for bone_name in KEPT:
		var bone := skeleton.find_bone(bone_name)
		if bone_name.begins_with("Lower"):
			var limb := StringName(bone_name.replace("Lower", "Upper"))
			_widen(limb, maxf(1.0 + LIMBS[limb] * amount, 0.7))
		var size := 1.0 + 0.35 * maxf(amount, 0.0) if bone_name == &"Neck" else 1.0
		var place := skeleton.get_bone_global_pose(bone).origin
		skeleton.set_bone_global_pose(bone, Transform3D(kept[bone_name].scaled(Vector3.ONE * size), place))


func _widen(bone_name: StringName, ratio: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	skeleton.set_bone_pose_scale(bone, skeleton.get_bone_pose_scale(bone) * Vector3(ratio, 1.0, ratio))


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if is_instance_valid(_look):
		for mesh: MeshInstance3D in _look.find_children("*", "MeshInstance3D", true, false):
			result.append(mesh)
	return result
