class_name ElectrocutedLook
extends Node3D
## Stripeffecten op iemand die onder stroom staat: röntgenflitsen en vonken,
## daarna roet, rechtopstaand haar en rook. Verandert niets aan zijn materialen,
## er komt alleen een laag overheen.

const SOOT := Color(0.035, 0.03, 0.03, 0.86)
const XRAY := Color(0.01, 0.03, 0.1, 0.97)
const FLASH_TIME := 0.085
const BONES: Array = [
	["Hips", "Chest", 0.05], ["Chest", "Head", 0.04],
	["UpperArm.L", "UpperArm.R", 0.035], ["UpperLeg.L", "UpperLeg.R", 0.06],
	["UpperArm.L", "LowerArm.L", 0.04], ["LowerArm.L", "Wrist.L", 0.035],
	["UpperArm.R", "LowerArm.R", 0.04], ["LowerArm.R", "Wrist.R", 0.035],
	["UpperLeg.L", "LowerLeg.L", 0.05], ["LowerLeg.L", "Foot.L", 0.04],
	["UpperLeg.R", "LowerLeg.R", 0.05], ["LowerLeg.R", "Foot.R", 0.04],
]

## Waar de vonken vandaan komen, in de wereld.
var source: Vector3

var _look: CharacterLook
var _skeleton: Skeleton3D
var _overlay := StandardMaterial3D.new()
var _xray := MeshInstance3D.new()
var _smoke: CPUParticles3D
var _is_live: bool = true
var _next_flash: float = 0.0


static func start(parent: Node, look: CharacterLook, from: Vector3) -> ElectrocutedLook:
	var result := ElectrocutedLook.new()
	result._look = look
	result.source = from
	parent.add_child(result)
	return result


func _ready() -> void:
	top_level = true
	process_priority = 100 # na de animaties, anders loopt het geraamte achter
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skeleton = _look.find_children("*", "Skeleton3D", true, false)[0]
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(SOOT, 0.0)
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _overlay
	_xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_xray)
	if not _look.appearance.is_bald():
		_raise_hair()


## De stroom is eraf: wat overblijft is roet en rook.
func burn_out() -> void:
	_is_live = false
	_xray.visible = false
	_overlay.albedo_color = SOOT
	_smoke = SmokePuffs.make(16, 0.38, 2.4)
	add_child(_smoke)
	_smoke.global_position = _head()
	# Na een tijdje is het op.
	var tween := create_tween()
	tween.tween_interval(9.0)
	tween.tween_callback(func() -> void: _smoke.emitting = false)


func _process(delta: float) -> void:
	if not is_instance_valid(_look):
		queue_free()
		return
	if not _is_live:
		_smoke.global_position = _head()
		return
	if _xray.visible:
		_draw_bones()
	_next_flash -= delta
	if _next_flash > 0.0:
		return
	_next_flash = FLASH_TIME
	_xray.visible = not _xray.visible
	_overlay.albedo_color = XRAY if _xray.visible else Color(0.75, 0.9, 1.0, 0.35)
	if _xray.visible:
		_draw_bones()
	for i in 2:
		var bone: Array = BONES.pick_random()
		var at := _look.bone_position(bone[1])
		var away := Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1)).normalized()
		SparkArc.burst(self, at, at + away * randf_range(0.25, 0.5), 0.028)
	SparkArc.burst(self, source, _look.bone_position(["Wrist.L", "Wrist.R", "Head"].pick_random()), 0.035)


func _head() -> Vector3:
	return _look.bone_position("Head_end")


func _draw_bones() -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _bone_material())
	for bone: Array in BONES:
		SparkArc.add_rod(mesh, _look.bone_position(bone[0]), _look.bone_position(bone[1]), bone[2])
	var neck := _look.bone_position("Head")
	var top := _head()
	# Ribben, dwars op de rug.
	var low := _look.bone_position("Abdomen")
	var high := _look.bone_position("Chest")
	var across := (_look.bone_position("UpperArm.R") - _look.bone_position("UpperArm.L")) * 0.42
	for i in 3:
		var middle := low.lerp(high, 0.35 + i * 0.27)
		SparkArc.add_rod(mesh, middle - across, middle + across, 0.03)
	# Een blokkerige schedel: dicht vanuit elke hoek, met een smallere kaak.
	var middle := neck.lerp(top, 0.66)
	var ear := across.normalized() * 0.1
	var brow := (top - neck).cross(ear).normalized() * 0.1
	for half: Vector3 in [(top - neck).normalized() * 0.09, ear, brow]:
		SparkArc.add_rod(mesh, middle - half, middle + half, 0.19)
	SparkArc.add_rod(mesh, neck.lerp(top, 0.15), middle, 0.12)
	mesh.surface_end()
	_xray.mesh = mesh


static func _bone_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.92, 0.97, 1.0)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = 5
	return material


## Pieken op het hoofd, gebouwd in rusthouding zoals de accessoires van CharacterLook.
func _raise_hair() -> void:
	var placement := CharacterParts.placement(_look.appearance.model)
	var bone := _skeleton.find_bone("Head")
	var rest := _skeleton.get_bone_global_rest(bone)
	var top: Vector3 = placement * _skeleton.get_bone_global_rest(_skeleton.find_bone("Head_end")).origin
	var middle := top + Vector3(0, -0.10, 0.0)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.032
	cone.height = 0.2
	cone.radial_segments = 5
	cone.rings = 0
	var tool := SurfaceTool.new()
	for i in 17:
		var tilt := deg_to_rad(12.0 + 72.0 * sqrt(i / 16.0))
		var direction := Vector3.UP.rotated(Vector3.RIGHT, tilt).rotated(Vector3.UP, i * 2.4)
		var pose := Basis(Quaternion(Vector3.UP, direction))
		tool.append_from(cone, 0, Transform3D(pose, middle + direction * 0.15))
	var material := StandardMaterial3D.new()
	material.albedo_color = _look.appearance.hair_color.darkened(0.45)
	material.roughness = 0.9

	var attachment := BoneAttachment3D.new()
	_skeleton.add_child(attachment)
	attachment.bone_name = "Head"
	var hair := MeshInstance3D.new()
	hair.mesh = tool.commit()
	hair.material_override = material
	hair.transform = rest.affine_inverse() * placement.affine_inverse()
	attachment.add_child(hair)
