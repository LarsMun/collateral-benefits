class_name NetworkLabel
extends Sabotage
## The network number on a desk. Whoever copies it can disconnect that workstation in the
## server room, see PatchPanel. Anyone may see it being overwritten.

const PLACE := Vector3(-0.7, 0.747, 0.3)

var panel: PatchPanel

@onready var desk: Workstation = get_parent()


func _ready() -> void:
	super()
	label = "ACTION_NOTE_NETWORK"
	work_time = 0.5
	position = PLACE
	var card := MeshInstance3D.new()
	var paper := QuadMesh.new()
	paper.size = Vector2(0.15, 0.09)
	paper.orientation = PlaneMesh.FACE_Y
	paper.material = preload("res://world/furniture/materials/note_yellow.tres")
	card.mesh = paper
	card.rotation.y = 0.12
	add_child(card)
	var number := Label3D.new()
	number.text = panel.number_of(desk)
	number.font_size = 48
	number.pixel_size = 0.0012
	number.modulate = Color(0.1, 0.1, 0.1)
	number.outline_size = 0
	number.shaded = true
	number.rotation = Vector3(-PI / 2.0, 0.12, 0.0)
	number.position.y = 0.002
	add_child(number)


func precedence(_actor: Node3D) -> float:
	return -0.3 # clutter does not go before work


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return panel.noted != desk


func perform(_actor: Node3D) -> bool:
	panel.noted = desk
	performed.emit()
	get_tree().call_group("office_hud", "announce", Texts.one("NETWORK_NOTED", {"number": panel.number_of(desk)}))
	return true
