class_name OfficeRoom
extends Node3D
## A room on the floor. Sits in the middle; size is width and depth.

## Code from text/office.csv; whoever shows it translates it with Texts.one.
@export var display_name: String = "ROOM_OTHER"
@export var size: Vector2 = Vector2(8, 8)


func _ready() -> void:
	add_to_group("rooms")


func contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= size.x / 2.0 and absf(local.z) <= size.y / 2.0


func spots() -> Array[Spot]:
	var result: Array[Spot] = []
	for child in get_children():
		if child is Spot:
			result.append(child)
	return result


## The room a point lies in, or null in the corridor.
static func at(tree: SceneTree, point: Vector3) -> OfficeRoom:
	for room: OfficeRoom in tree.get_nodes_in_group("rooms"):
		if room.contains(point):
			return room
	return null
