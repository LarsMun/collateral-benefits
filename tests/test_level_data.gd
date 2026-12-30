extends TestCase
## What the level scenes say about their rooms and furniture, read without
## putting anything in the game.

const K := ThrownItem.Kind


func test_rooms_say_what_lies_around_by_kind() -> void:
	var expected: Dictionary[String, Array] = {
		"res://office/floor/copy_room.tscn": [K.BINDER, K.STAPLER, K.BIN],
		"res://office/floor/meeting_room.tscn": [K.MUG, K.BINDER, K.PLANT],
		"res://office/floor/canteen.tscn": [K.MUG, K.MUG, K.PLANT, K.BIN],
		"res://levels/test_level/test_level.tscn": [[K.PLANT], [K.MUG, K.BIN]],
	}
	for path in expected:
		var found: Array = _loose_things_in(path)
		var wanted: Array = expected[path] if expected[path][0] is Array else [expected[path]]
		check_equal(found.size(), wanted.size(), "rooms with loose things in %s" % path)
		for i in mini(found.size(), wanted.size()):
			check(found[i] is Array[LooseThing.Kind], "a typed list of kinds in %s" % path)
			check_equal(Array(found[i]), wanted[i], "loose things in %s" % path)


func test_workstation_has_a_desk_place() -> void:
	var state := (load("res://world/furniture/workstation.tscn") as PackedScene).get_state()
	var place := Vector3.INF
	for node in state.get_node_count():
		if state.get_node_name(node) == &"DeskPlace":
			for prop in state.get_node_property_count(node):
				if state.get_node_property_name(node, prop) == &"transform":
					place = (state.get_node_property_value(node, prop) as Transform3D).origin
	check_equal(place, Vector3(0.7, 0, 0.32), "the desk place lies on the desk top's spot")


## The loose_things of every Room node in this scene, in scene order.
func _loose_things_in(path: String) -> Array:
	var state := (load(path) as PackedScene).get_state()
	var lists: Array = []
	for node in state.get_node_count():
		for prop in state.get_node_property_count(node):
			if state.get_node_property_name(node, prop) == &"loose_things":
				lists.append(state.get_node_property_value(node, prop))
	return lists
