class_name Fanning
extends SkeletonModifier3D
## Zich koelte toewuiven met een vel papier, bovenop de lopende animatie. Met wat
## zweetdruppels, zodat je het van ver ziet.

const BLEND_TIME := 0.4
const SHEET := Vector3(0.21, 0.26, 0.004)

var _look: CharacterLook
var _weight: float = 0.0
var _goal: float = 1.0
var _time: float = randf_range(0.0, 5.0)
var _pace: float = randf_range(9.0, 12.0)
var _paper: BoneAttachment3D
var _drops: CPUParticles3D


static func attach_to(look: CharacterLook) -> Fanning:
	var fan := Fanning.new()
	fan._look = look
	look._skeleton.add_child(fan)
	return fan


func _ready() -> void:
	var skeleton := get_skeleton()
	_paper = BoneAttachment3D.new()
	skeleton.add_child(_paper)
	_paper.bone_name = "Wrist.R"
	var sheet := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = SHEET
	mesh.material = preload("res://office/furniture/materials/paper.tres")
	sheet.mesh = mesh
	# Het skelet heeft een eigen schaal; het papier niet.
	var bone_scale := (skeleton.global_basis * skeleton.get_bone_global_rest(skeleton.find_bone("Wrist.R")).basis).get_scale()
	sheet.scale = Vector3.ONE / bone_scale
	sheet.position = Vector3(0.0, 0.2, 0.0) / bone_scale
	_paper.add_child(sheet)
	_drops = _make_drops()
	_look.add_child(_drops)


func _exit_tree() -> void:
	for part: Node in [_paper, _drops]:
		if is_instance_valid(part):
			part.queue_free()


## Legt het papier neer en verdwijnt.
func stop() -> void:
	if not is_inside_tree():
		queue_free()
		return
	_goal = 0.0
	_drops.emitting = false
	get_tree().create_timer(BLEND_TIME + 0.7, false, true).timeout.connect(queue_free)


func _process_modification_with_delta(delta: float) -> void:
	_time += delta
	_weight = move_toward(_weight, _goal, delta / BLEND_TIME)
	_paper.visible = _weight > 0.5
	if _weight <= 0.0:
		return
	var skeleton := get_skeleton()
	var head := _in_look("Head").origin
	_drops.position = head + Vector3.UP * 0.12
	var swing := sin(_time * _pace)
	var weight := smoothstep(0.0, 1.0, _weight)
	# Hoofd achterover en een beetje opzij, van het bureau af.
	_turn("Neck", Vector3(6, -8, 0) * weight)
	_turn("Head", Vector3(10 + 2.0 * sin(_time * 1.3), -8, 4) * weight)
	var hand := head + Vector3(0.24, -0.12 + 0.015 * swing, -0.3 + 0.03 * swing)
	_reach(hand, weight)
	# Het papier staat rechtop voor zijn gezicht en waaiert.
	var up := Vector3(-0.25, 1.0, 0.3 * swing).normalized()
	var toward := (head + Vector3.UP * 0.05 - hand)
	var side := up.cross(toward).normalized()
	_set_basis("Wrist.R", Basis(side, up, side.cross(up)), weight)


## Zet de rechterhand op `hand` (vanuit het personage) met de elleboog omlaag.
func _reach(hand: Vector3, weight: float) -> void:
	var shoulder := _in_look("UpperArm.R").origin
	var elbow := _in_look("LowerArm.R").origin
	var wrist := _in_look("Wrist.R").origin
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(wrist)
	var line := hand - shoulder
	var length := clampf(line.length(), absf(upper - lower) + 0.01, upper + lower - 0.01)
	line = line.normalized()
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var pole := Vector3(0.7, -1.0, 0.1)
	pole = (pole - line * pole.dot(line)).normalized()
	var bend := shoulder + line * along + pole * sqrt(maxf(upper * upper - along * along, 0.0))
	_aim("UpperArm.R", elbow - shoulder, bend - shoulder, weight)
	_aim("LowerArm.R", _in_look("Wrist.R").origin - _in_look("LowerArm.R").origin,
			shoulder + line * length - _in_look("LowerArm.R").origin, weight)


func _aim(bone_name: String, from: Vector3, to: Vector3, weight: float) -> void:
	var turn := Quaternion.IDENTITY.slerp(Quaternion(from.normalized(), to.normalized()), weight)
	_set_basis(bone_name, Basis(turn) * _in_look(bone_name).basis.orthonormalized(), 1.0)


## Stand van een bot gezien vanuit het personage.
func _in_look(bone_name: String) -> Transform3D:
	var skeleton := get_skeleton()
	return _look.global_transform.affine_inverse() * skeleton.global_transform \
			* skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))


func _set_basis(bone_name: String, wanted: Basis, weight: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var axes := (skeleton.global_basis.inverse() * _look.global_basis).orthonormalized()
	var pose := skeleton.get_bone_global_pose(bone)
	var size := pose.basis.get_scale()
	var turned := pose.basis.get_rotation_quaternion().slerp((axes * wanted).get_rotation_quaternion(), weight)
	pose.basis = Basis(turned).scaled_local(size)
	skeleton.set_bone_global_pose(bone, pose)


func _turn(bone_name: String, degrees: Vector3) -> void:
	_set_basis(bone_name, Basis.from_euler(degrees * (PI / 180.0)) * _in_look(bone_name).basis.orthonormalized(), 1.0)


static func _make_drops() -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.85, 0.95)
	material.roughness = 0.1
	material.emission_enabled = true
	material.emission = Color(0.4, 0.65, 0.8)
	material.emission_energy_multiplier = 0.4
	var drop := SphereMesh.new()
	drop.radius = 0.02
	drop.height = 0.055
	drop.radial_segments = 8
	drop.rings = 4
	drop.material = material
	var drops := CPUParticles3D.new()
	drops.mesh = drop
	drops.amount = 5
	drops.lifetime = 0.8
	drops.local_coords = false
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drops.emission_sphere_radius = 0.1
	drops.direction = Vector3.UP
	drops.spread = 55.0
	drops.initial_velocity_min = 0.9
	drops.initial_velocity_max = 1.5
	drops.gravity = Vector3(0, -5.0, 0)
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return drops
