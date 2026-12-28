class_name RestrictedArea
extends Node
## Maakt van de OfficeRoom erboven verboden gebied voor de speler. Wie hem daar
## ziet, ook door de deuropening, waarschuwt één keer en slaat daarna alarm
## (zie Watcher). Zolang de speler er is, staat dat in beeld.

@onready var room: OfficeRoom = get_parent()


func _ready() -> void:
	add_to_group("restricted_areas")
	add_child(RestrictedNotice.new())


func contains(point: Vector3) -> bool:
	return room.contains(point)


## Het verboden gebied waar een punt in ligt, of null.
static func at(tree: SceneTree, point: Vector3) -> RestrictedArea:
	for area: RestrictedArea in tree.get_nodes_in_group("restricted_areas"):
		if area.contains(point):
			return area
	return null


## De speler als die in dit gebied is, anders null.
func trespasser() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return player if player != null and contains(player.global_position) else null
