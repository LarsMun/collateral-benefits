class_name CakePlate
extends RefCounted
## Little plate with a slice of cake in the left hand. Throwing it away is enough to clear it up.

const PAPER := preload("res://office/furniture/materials/paper.tres")
const CAKE := preload("res://office/furniture/materials/cake_brown.tres")
const FROSTING := preload("res://office/furniture/materials/frosting.tres")
## A bit bigger than real, otherwise you cannot see it at playing distance.
const RADIUS := 0.115


static func give_to(look: CharacterLook) -> Node3D:
	if look.appearance == null:
		return null
	var model := look.appearance.model
	var skeleton: Skeleton3D = look.find_children("*", "Skeleton3D", true, false)[0]
	var attachment := BoneAttachment3D.new()
	skeleton.add_child(attachment)
	attachment.bone_name = "Wrist.L"
	# In rest pose the hand points sideways with the palm down; so the palm is underneath.
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Wrist.L"))
	var placement := CharacterParts.placement(model)
	var plate := Node3D.new()
	plate.transform = rest.affine_inverse() * placement.affine_inverse() \
			* Transform3D(Basis(Vector3.BACK, PI), placement * rest.origin + Vector3(-0.13, -0.035, 0.0))
	attachment.add_child(plate)
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS * 0.75
	disc.height = 0.012
	disc.radial_segments = 16
	_add(plate, disc, PAPER, Vector3.ZERO)
	for layer: Array in [[0.055, 0.034, CAKE], [0.018, 0.07, FROSTING]]:
		var wedge := PrismMesh.new()
		wedge.size = Vector3(0.11, 0.13, layer[0])
		_add(plate, wedge, layer[2], Vector3(0, layer[1], 0), Vector3(-PI / 2.0, 0, 0))
	return attachment


static func _add(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = turn
	parent.add_child(node)
