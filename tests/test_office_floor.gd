extends TestCase

const FLOOR := preload("res://office/office_floor.tscn")
const ROOMS := ["Kantoortuin", "Vergaderzaal", "Rookbalkon", "Serverruimte",
		"Bewaking", "Kopieerruimte", "Toiletten", "Kantine"]

var _level: Node3D


func _load() -> void:
	_level = FLOOR.instantiate()
	stage.add_child(_level)
	var navigation: NavigationRegion3D = _level.get_node("Navigation")
	var ready := await until(func() -> bool:
		return NavigationServer3D.map_get_path(navigation.get_navigation_map(),
				_lift(), _spots()[0].global_position, true).size() > 1, 10.0)
	check(ready, "looproutes zijn berekend")


func _spots() -> Array[Spot]:
	return Spot.of_kind(get_tree(), Spot.Kind.DESK)


func _lift() -> Vector3:
	return Spot.of_kind(get_tree(), Spot.Kind.LIFT)[0].global_position


func test_alle_ruimtes_en_plekken_zijn_er() -> void:
	await _load()
	var names := []
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		names.append(room.display_name)
		for spot in room.spots():
			check(room.contains(spot.global_position), "%s ligt in %s" % [spot.name, room.name])
	for wanted: String in ROOMS:
		check(names.has(wanted), "ruimte %s ontbreekt" % wanted)
	check(_spots().size() >= 10, "minstens tien werkplekken")
	for kind: int in Spot.Kind.values():
		check(not Spot.of_kind(get_tree(), kind).is_empty(),
				"geen plek van soort %s" % Spot.Kind.keys()[kind])


func test_elke_plek_is_bereikbaar_vanaf_de_lift() -> void:
	await _load()
	var map: RID = _level.get_node("Navigation").get_navigation_map()
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		var path := NavigationServer3D.map_get_path(map, _lift(), spot.global_position, true)
		var end := path[-1] if path.size() > 0 else Vector3.INF
		end.y = spot.global_position.y
		check(end.distance_to(spot.global_position) < 0.3,
				"%s onbereikbaar, pad stopt op %s" % [spot.name, end])


func test_testpersoon_loopt_alle_ruimtes_af() -> void:
	await _load()
	var tester: Person = _level.get_node("Tester")
	var visited := {}
	var done := await until(func() -> bool:
		var room := OfficeRoom.at(get_tree(), tester.global_position)
		if room:
			visited[room.display_name] = true
		return visited.size() >= ROOMS.size(), 240.0)
	check(done, "alleen bezocht: %s" % [visited.keys()])
