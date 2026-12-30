class_name BonelessLook
extends SkeletonModifier3D
## The descaler dissolves his bones: discolours him, and makes bone after bone
## give way. Works after the animations and changes nothing about his clothes,
## so stop() puts everything back. Every bone gives way at its own moment and
## by its own amount, so no two victims fold up the same.

## Bone -> [moment it starts to give (s after `start`), how much shorter it gets at most].
## Only bones that do not carry him: the animation lets the legs buckle.
const BONES: Dictionary[StringName, Vector2] = {
	&"Neck": Vector2(0.4, 0.5),
	&"UpperArm.L": Vector2(0.6, 0.22), &"UpperArm.R": Vector2(0.6, 0.22),
	&"LowerArm.L": Vector2(0.8, 0.25), &"LowerArm.R": Vector2(0.8, 0.25),
	&"Chest": Vector2(1.2, 0.3), &"Torso": Vector2(1.5, 0.3), &"Abdomen": Vector2(1.8, 0.28),
}
## After the collapse every bone, also in the legs, is this much shorter at most.
const SACK := 0.25
const GIVE_TIME := 0.9
## How opaque the colour is at its peak, for his face and for the rest.
const FACE_TINT := 0.62
const CLOTHES_TINT := 0.34

## 0 to 1: how badly he is discoloured.
var tint: float = 0.0
var color := Color.GREEN
## Seconds since the bones started to give way. Below 0: nothing yet.
var melt: float = -1.0
## 0 to 1: nothing holds any more, everything is a sack.
var sack: float = 0.0

var _look: CharacterLook
var _face := StandardMaterial3D.new()
var _clothes := StandardMaterial3D.new()
var _time: float = 0.0
## Per bone: [moment, amount], with a little chance in it.
var _bones: Dictionary[StringName, Vector2] = {}
var _sack_bones: Dictionary[StringName, float] = {}


static func attach_to(look: CharacterLook, sick_color: Color) -> BonelessLook:
	var result := BonelessLook.new()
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
	var pace := randf_range(0.8, 1.2)
	for bone_name in BONES:
		var plan := BONES[bone_name]
		_bones[bone_name] = Vector2(plan.x * pace + randf_range(-0.15, 0.15), plan.y * randf_range(0.75, 1.2))
	var skeleton := get_skeleton()
	for bone in skeleton.get_bone_count():
		_sack_bones[skeleton.get_bone_name(bone)] = SACK * randf_range(0.6, 1.0)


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
	if skeleton == null or melt < 0.0:
		return
	for bone in skeleton.get_bone_count():
		var bone_name := StringName(skeleton.get_bone_name(bone))
		var give := 0.0
		if _bones.has(bone_name):
			var plan := _bones[bone_name]
			give = smoothstep(plan.x, plan.x + GIVE_TIME, melt) * plan.y
		give = lerpf(give, maxf(give, _sack_bones.get(bone_name, 0.0)), sack)
		if give > 0.0:
			_shorten(skeleton, bone, 1.0 - give)


## The joints below this bone come closer: the bone is going.
func _shorten(skeleton: Skeleton3D, bone: int, factor: float) -> void:
	for child in skeleton.get_bone_children(bone):
		skeleton.set_bone_pose_position(child, skeleton.get_bone_pose_position(child) * factor)


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if is_instance_valid(_look):
		for mesh: MeshInstance3D in _look.find_children("*", "MeshInstance3D", true, false):
			result.append(mesh)
	return result
