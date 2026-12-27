class_name BloatedLook
extends SkeletonModifier3D
## Laat iemand opzwellen en van kleur verschieten. Werkt na de animaties en
## verandert niets aan zijn kleding, dus stop() zet alles terug.

## Van heup naar borst: hoeveel keer breder bij een volle ballon.
const BELLY: Dictionary[StringName, float] = {
	&"Hips": 1.6, &"Abdomen": 2.9, &"Torso": 3.1, &"Chest": 1.7,
}
const LIMBS: Dictionary[StringName, float] = {
	&"UpperArm.L": 0.7, &"UpperArm.R": 0.7, &"UpperLeg.L": 0.75, &"UpperLeg.R": 0.75,
}
## Deze zitten eraan vast, maar horen niet mee te groeien.
const KEPT: Array[StringName] = [&"Neck", &"Shoulder.L", &"Shoulder.R",
	&"LowerArm.L", &"LowerArm.R", &"LowerLeg.L", &"LowerLeg.R"]
## Hoe dekkend de kleur op zijn hoogst is, voor zijn gezicht en voor de rest.
const FACE_TINT := 0.62
const CLOTHES_TINT := 0.34

## 0 is gewoon, 1 is een ballon, iets onder 0 is een lege ballon.
var amount: float = 0.0
## 0 tot 1: hoe erg hij verkleurd is.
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
		meshes[i].material_overlay = _face if i == 0 else _clothes # het hoofd komt eerst


func stop() -> void:
	for mesh in _meshes():
		if mesh.material_overlay in [_face, _clothes]:
			mesh.material_overlay = null
	queue_free()


## Plek van zijn mond in de wereld, en waar die heen wijst.
func mouth() -> Transform3D:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone("Head")
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var place := Transform3D(_look.global_basis.orthonormalized(), pose.origin)
	return place.translated(pose.basis.y.normalized() * 0.06)


func _process(delta: float) -> void:
	_time += delta
	# Golft heen en weer tussen ziek en nog zieker.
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
	for bone_name in BELLY: # elk aan de vorige vast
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
