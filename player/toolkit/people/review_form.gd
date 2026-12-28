class_name ReviewForm
extends Node3D
## Het ingevulde formulier op zijn borst, met het potlood er rechtop doorheen.

const SHEET := Vector3(0.24, 0.006, 0.32)
const PENCIL_LENGTH := 0.2


static func pin_to(person: Person) -> ReviewForm:
	var form := ReviewForm.new()
	form.name = "ReviewForm"
	person.add_child(form)
	var chest := person.look.bone_position("Torso")
	form.global_position = chest + Vector3.UP * 0.17
	# Leesbaar vanaf zijn voeten, een beetje scheef: het moest snel.
	form.rotation.y = PI + 0.2
	return form


func _ready() -> void:
	_box(SHEET, Vector3.ZERO, Stationery.PAPER)
	for i in 4:
		_box(Vector3(0.15, 0.002, 0.008), Vector3(0.01, 0.005, -0.1 + i * 0.035), Stationery.PENCIL)
	var stamp := Label3D.new()
	stamp.text = "NIET\nVOLDAAN"
	stamp.font_size = 40
	stamp.pixel_size = 0.0011
	stamp.outline_size = 0
	stamp.line_spacing = -12
	stamp.modulate = Stationery.BLUE
	stamp.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.15, 0)), Vector3(0, 0.007, 0.09))
	add_child(stamp)
	var pencil := Node3D.new()
	pencil.position = Vector3(0.02, 0, 0.0)
	pencil.rotation = Vector3(0.18, 0, -0.15)
	add_child(pencil)
	_box(Vector3(0.016, PENCIL_LENGTH, 0.016), Vector3(0, PENCIL_LENGTH / 2.0, 0), Color("c9962e"), pencil)
	_box(Vector3(0.018, 0.02, 0.018), Vector3(0, PENCIL_LENGTH, 0), Color("c98a86"), pencil)


func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	box.material = material
	node.mesh = box
	node.position = at
	parent.add_child(node)
