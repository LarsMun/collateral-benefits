class_name RestrictedArea
extends Node
## Makes the OfficeRoom above it a restricted area for the player. Whoever sees
## him there, also through the doorway, warns once and then raises the alarm
## (see Watcher). While the player is there, it is shown on screen.

@onready var room: OfficeRoom = get_parent()


func _ready() -> void:
	add_to_group("restricted_areas")
	add_child(RestrictedNotice.new())


func contains(point: Vector3) -> bool:
	return room.contains(point)


## The restricted area a point lies in, or null.
static func at(tree: SceneTree, point: Vector3) -> RestrictedArea:
	for area: RestrictedArea in tree.get_nodes_in_group("restricted_areas"):
		if area.contains(point):
			return area
	return null


## The player if he is in this area, otherwise null.
func trespasser() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return player if player != null and contains(player.global_position) else null
