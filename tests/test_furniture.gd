extends TestCase

const FOLDER := "res://office/furniture/"
const SCENES := ["desk", "office_chair", "computer", "desk_clutter_a", "desk_clutter_b",
		"desk_clutter_c", "plant_large", "filing_cabinet", "printer_small", "water_cooler",
		"trash_bin", "whiteboard", "workstation"]
const SOLID := ["desk", "plant_large", "filing_cabinet", "printer_small", "water_cooler", "whiteboard"]


func _place(scene: String) -> Node3D:
	var node: Node3D = (load(FOLDER + scene + ".tscn") as PackedScene).instantiate()
	stage.add_child(node)
	return node


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		result.append(mesh)
	return result


## Omvang van alle meshes samen, in wereldcoördinaten.
func _bounds(node: Node) -> AABB:
	var total := AABB()
	for mesh in _meshes(node):
		var box := mesh.global_transform * mesh.get_aabb()
		total = box if total.size == Vector3.ZERO else total.merge(box)
	return total


func test_alle_scenes_laden_met_mesh_en_materiaal() -> void:
	for scene: String in SCENES:
		var node := _place(scene)
		check(not _meshes(node).is_empty(), "%s heeft geen meshes" % scene)
		for mesh in _meshes(node):
			check(mesh.mesh != null, "%s/%s mist zijn mesh" % [scene, mesh.name])
			if mesh.mesh:
				for i in mesh.mesh.get_surface_count():
					check(mesh.mesh.surface_get_material(i) != null, "%s/%s mist een materiaal" % [scene, mesh.name])


func test_meubels_staan_op_de_vloer() -> void:
	for scene: String in SCENES:
		if scene.begins_with("desk_clutter") or scene == "computer":
			continue
		var bottom := _bounds(_place(scene)).position.y
		check(absf(bottom) < 0.01, "%s begint op %.3f m" % [scene, bottom])


func test_bureaumaat_klopt() -> void:
	var desk := _place("desk")
	var bounds := _bounds(desk)
	check(absf(bounds.size.x - 1.6) < 0.01, "breedte is %.3f" % bounds.size.x)
	check(absf(bounds.size.z - 0.8) < 0.01, "diepte is %.3f" % bounds.size.z)
	check(bounds.end.y <= 1.201, "paneel is %.3f hoog" % bounds.end.y)
	var frame: MeshInstance3D = desk.get_node("Frame")
	check(absf(frame.get_aabb().end.y - 0.74) < 0.01, "bladhoogte is %.3f" % frame.get_aabb().end.y)


func test_stoel_heeft_losse_onderdelen() -> void:
	var chair := _place("office_chair")
	for part: String in ["Base", "GasSpring", "Seat"]:
		check(chair.get_node_or_null(part) is MeshInstance3D, "%s ontbreekt" % part)
	var spring: MeshInstance3D = chair.get_node("GasSpring")
	var spring_top := spring.position.y + spring.get_aabb().end.y
	check(absf(spring_top - chair.get_node("Seat").position.y) < 0.01, "zitting rust op de gasveer")


func test_botsing_alleen_op_grote_meubels() -> void:
	for scene: String in SCENES:
		var bodies := _place(scene).find_children("*", "StaticBody3D", true, false)
		check_equal(bodies.size(), 1 if scene in SOLID or scene == "workstation" else 0, "botsing van %s" % scene)
		for body: StaticBody3D in bodies:
			check_equal(body.collision_layer, 4, "%s op laag props" % scene)
			check_equal(body.collision_mask, 0, "%s zonder mask" % scene)


func test_werkplek_varianten() -> void:
	var station: Workstation = _place("workstation")
	for variant in 3:
		station.clutter = variant
		var letter: String = ["A", "B", "C"][variant]
		check(station.has_node("DeskClutter" + letter), "variant %s staat op het bureau" % letter)
		check(_meshes(station).size() < 40, "te veel losse meshes")
	station.clutter = Workstation.Clutter.GEEN
	check_equal(_meshes(station).size(), 11, "zonder rommel blijven bureau, stoel en computer over")


func test_werkplek_seed_is_vast_en_verschillend() -> void:
	var one: Workstation = _place("workstation")
	var two: Workstation = _place("workstation")
	one.seed = 7
	two.seed = 7
	var chair_one: Node3D = one.get_node("Chair")
	var chair_two: Node3D = two.get_node("Chair")
	check_equal(chair_one.transform, chair_two.transform, "zelfde seed geeft zelfde stoel")
	two.seed = 8
	check(chair_one.transform != chair_two.transform, "andere seed geeft andere stoel")
	check(absf(chair_two.position.z - 1.05) <= 0.031, "stoel blijft op z = 1,05")
