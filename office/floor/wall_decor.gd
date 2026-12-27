extends Node3D
## Spullen die aan een muur hangen. Zakt die muur (zie Cutaway), dan gaan ze mee
## uit beeld, anders blijven posters in de lucht zweven.

const MIN_HEIGHT := 0.3
const REACH := 0.35

## Wat er hangt -> de muur waar het aan hangt.
var _walls: Dictionary[Node3D, MeshInstance3D] = {}
var _view: RoomView


func _ready() -> void:
	_find_walls.call_deferred()


func _process(_delta: float) -> void:
	if _view == null or _view.cutaway == null:
		_view = get_tree().get_first_node_in_group("room_view") as RoomView
		return
	for thing in _walls:
		thing.visible = _view.cutaway.cut_of(_walls[thing]) < 0.5


func _find_walls() -> void:
	for structure in get_tree().get_nodes_in_group("nav_static"):
		for mesh: MeshInstance3D in structure.find_children("Mesh", "MeshInstance3D"):
			var box := (mesh.global_transform * mesh.get_aabb()).grow(REACH)
			if box.end.y < 1.0:
				continue # vloer
			for thing: Node3D in get_children():
				if thing.global_position.y > MIN_HEIGHT and box.has_point(thing.global_position):
					_walls[thing] = mesh
