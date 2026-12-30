extends TestCase
## Fire alarm call points hang where the level puts its markers.

const OFFICE_FLOOR := "res://office/office_floor.tscn"
const TEST_LEVEL := "res://levels/test_level/test_level.tscn"
## Where the office call points hung before they came from markers.
const OFFICE_PLACES: Array[Transform3D] = [
	Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(-12.0, 0.98, -1.55)),
	Transform3D(Basis.IDENTITY, Vector3(7.7, 0.98, -5.75)),
]


func _call_points(alarm: FireAlarm) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in alarm.get_children():
		if node.has_node("Sabotage"):
			result.append(node)
	return result


func _marker(at: Transform3D) -> Marker3D:
	var marker := Marker3D.new()
	marker.add_to_group(FireAlarm.PLACES)
	marker.transform = at
	stage.add_child(marker)
	return marker


## The transforms of the markers a scene file puts in the call point group.
func _marked_places(path: String) -> Array[Transform3D]:
	var state := (load(path) as PackedScene).get_state()
	var result: Array[Transform3D] = []
	for node in state.get_node_count():
		if not FireAlarm.PLACES in state.get_node_groups(node):
			continue
		for property in state.get_node_property_count(node):
			if state.get_node_property_name(node, property) == &"transform":
				result.append(state.get_node_property_value(node, property))
	return result


func test_call_points_appear_at_the_markers() -> void:
	var places: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(1.0, 0.98, 2.0)),
		Transform3D(Basis.IDENTITY, Vector3(-3.0, 0.98, 4.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(5.0, 0.98, -1.0)),
	]
	for place in places:
		_marker(place)
	var holder := Node3D.new()
	holder.position = Vector3(2.0, 0.0, -7.0)
	stage.add_child(holder)
	var alarm := FireAlarm.new()
	holder.add_child(alarm)
	var points := _call_points(alarm)
	check_equal(points.size(), places.size(), "one call point per marker")
	for i in mini(points.size(), places.size()):
		check(points[i].global_transform.is_equal_approx(places[i]), "call point %d at its marker (%s)" % [i, points[i].global_transform])
		check(points[i].get_node("Sabotage") is AlarmSabotage, "call point %d can be broken" % i)


func test_no_markers_no_call_points() -> void:
	var alarm := FireAlarm.new()
	stage.add_child(alarm)
	check_equal(_call_points(alarm).size(), 0, "no call points without markers")


func test_office_places_are_unchanged() -> void:
	var found := _marked_places(OFFICE_FLOOR)
	check_equal(found.size(), OFFICE_PLACES.size(), "the office marks two call points")
	for i in mini(found.size(), OFFICE_PLACES.size()):
		check(found[i].is_equal_approx(OFFICE_PLACES[i]), "office call point %d where it was (%s)" % [i, found[i]])


func test_test_level_has_no_call_points() -> void:
	check_equal(_marked_places(TEST_LEVEL).size(), 0, "the test level marks no call points")
