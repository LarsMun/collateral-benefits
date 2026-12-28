extends TestCase
## Meekijken: ruimtes tonen, muren laten zakken, ongevallen en de camera zelf.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const SHELL := preload("res://office/look/open_office_shell.tscn")
const CORRIDOR := Vector3(0.0, 0.0, 2.4)
const ROOM_TIME := 0.6

var _level: Node3D
var _player: Node3D
var _rig: CameraRig
var _view: RoomView


## overview_left: hoe lang het overzicht nog duurt.
func _load(overview_left: float = 0.0) -> void:
	_level = FLOOR.instantiate()
	_player = _level.get_node("Player")
	_level.get_node("RoomView").free()
	_level.get_node("AccidentView").free()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_rig = _level.get_node("CameraRig")
	_rig.overview_time = overview_left
	_view = RoomView.new()
	_level.add_child(_view)
	stage.add_child(_level)
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _go(point: Vector3) -> void:
	_player.global_position = point
	await _wait(ROOM_TIME)


func _room(room_name: String) -> OfficeRoom:
	return _level.get_node("Rooms/" + room_name)


func _wall(node_name: String) -> GeometryInstance3D:
	return _level.get_node("Room/%s/Mesh" % node_name)


func _accident(point: Vector3) -> Accident:
	var accident := Accident.new()
	accident.near_misses = 0
	accident.buildup_time = 0.5
	stage.add_child(accident)
	accident.global_position = point
	accident.arm()
	return accident


## Een slachtoffer dat alleen kan doodgaan.
func _victim(point: Vector3) -> Node3D:
	var body := Node3D.new()
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	stage.add_child(body)
	body.global_position = point
	return body


func test_kiest_in_elke_ruimte_de_juiste() -> void:
	await _load()
	var changes := []
	_view.room_changed.connect(func(room: OfficeRoom) -> void: changes.append(room))
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		await _go(room.global_position)
		check_equal(_view.current, room, "ruimte van de speler")
		check(_view.visibility_at(room.global_position) > 0.99, "%s is niet zichtbaar" % room.name)
		for other: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
			if other != room:
				check(_view.visibility_at(other.global_position) < 0.01,
						"%s zichtbaar vanuit %s" % [other.name, room.name])
		check(_view.visibility_at(CORRIDOR) < 0.01, "gang zichtbaar vanuit %s" % room.name)
	await _go(CORRIDOR)
	check_equal(_view.current, null, "de gang")
	check(_view.visibility_at(CORRIDOR) > 0.99, "de gang is zichtbaar")
	check_equal(changes.size(), 10, "aantal wisselingen")


func test_overgang_is_vloeiend_en_stabiel_op_de_drempel() -> void:
	await _load()
	await _go(Vector3(8.5, 0.0, 4.0))
	var kitchen := _room("Kantine").global_position
	_player.global_position = Vector3(8.5, 0.0, 6.1)
	await _wait(0.2)
	check_equal(_view.current, null, "op de drempel nog niet om")
	_player.global_position = Vector3(8.5, 0.0, 6.6)
	await _wait(0.15)
	var halfway := _view.visibility_at(kitchen)
	check(halfway > 0.1 and halfway < 0.9, "halverwege de overgang, kreeg %s" % halfway)
	await _wait(0.4)
	check(_view.visibility_at(kitchen) > 0.99, "overgang is af")


func test_personeel_alleen_in_de_eigen_ruimte() -> void:
	await _load()
	var tester: Person = PERSON.instantiate()
	_level.add_child(tester)
	tester.process_mode = Node.PROCESS_MODE_DISABLED
	tester.global_position = _room("Kantine").global_position
	await _go(CORRIDOR)
	check(not tester.look.visible, "collega in de kantine hoort onzichtbaar te zijn")
	check(tester.visible, "de persoon zelf blijft aan")
	await _go(_room("Kantine").global_position + Vector3.RIGHT)
	check(tester.look.visible, "collega in dezelfde ruimte is zichtbaar")
	await _go(CORRIDOR)
	_view.queue_free()
	await _frames(2)
	check(tester.look.visible, "zonder RoomView is iedereen weer zichtbaar")


func test_overzicht_toont_alles() -> void:
	await _load(0.5)
	check(_rig.in_overview(), "begint met overzicht")
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		check(_view.visibility_at(room.global_position) > 0.99, "%s hoort in het overzicht" % room.name)
	await _wait(0.2)
	check_equal(_view.cutaway.cut_of(_level.get_node("Rooms/Serverruimte/Furniture/Rack1/Rack")), 0.0, "meubels blijven staan in het overzicht")
	await _wait(1.2)
	check(_view.visibility_at(_room("Kantine").global_position) < 0.01, "daarna alleen de eigen ruimte")


func test_muren_zakken_maar_botsen_en_schaduw_blijven() -> void:
	await _load()
	await _go(_room("Kantine").global_position)
	var cut := _view.cutaway
	var south := _wall("CanteenSouth")
	check_equal(cut.cut_of(south), 1.0, "zuidmuur van de kantine zakt")
	check_equal(cut.cut_of(_wall("CanteenNorth2")), 0.0, "noordmuur van de kantine blijft staan")
	check_equal(south.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "alleen schaduw")
	var query := PhysicsRayQueryParameters3D.create(Vector3(4, 1, 10), Vector3(4, 1, 16), 1)
	check(not south.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "muur botst nog")
	await _go(CORRIDOR)
	check_equal(cut.cut_of(_wall("CanteenNorth2")), 1.0, "die muur staat wel voor de gang")
	await _go(_room("Serverruimte").global_position)
	await _wait(0.6)
	check_equal(cut.cut_of(south), 0.0, "zuidmuur staat weer overeind")
	check_equal(south.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "en is weer zichtbaar")


## Vanaf hoofd en borst mag er geen ondoorzichtig blok naar de camera staan.
func test_niets_verbergt_de_speler() -> void:
	await _load()
	var camera := get_viewport().get_camera_3d()
	var spots: Array[Vector3] = [Vector3(-9.0, 0.0, -4.5), Vector3(5.0, 0.0, -4.6), Vector3(0.0, 0.0, 5.3)]
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		spots.append(spot.global_position)
	for point in spots:
		await _go(point)
		for height: float in [1.2, 1.65]:
			var from := _player.global_position + Vector3.UP * height
			for box: MeshInstance3D in _level.find_children("Mesh", "MeshInstance3D", true, false):
				var area := box.global_transform * box.get_aabb()
				if area.intersects_segment(from, from + camera.global_basis.z * 30.0) != null:
					check(_view.cutaway.cut_of(box) >= Cutaway.GHOST, "%s verbergt de speler op %s" % [box.name, point])


func test_werkt_ook_met_het_kantoortuin_omhulsel() -> void:
	var shell: Node3D = SHELL.instantiate()
	stage.add_child(shell)
	var room := OfficeRoom.new()
	room.size = Vector2(22.25, 8.25)
	stage.add_child(room)
	var player := Node3D.new()
	stage.add_child(player)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
	stage.add_child(camera)
	camera.make_current()
	_view = RoomView.new()
	_view.target = player
	stage.add_child(_view)
	await _wait(ROOM_TIME)
	var cut := _view.cutaway
	check_equal(cut.cut_of(shell.get_node("Structure/WallSouth/Mesh1")), 1.0, "zuidmuur zakt")
	check_equal(cut.cut_of(shell.get_node("Structure/WallNorth/Header")), 0.0, "noordmuur blijft")
	check_equal(cut.cut_of(shell.get_node("AiScreen/Casing")), 0.0, "scherm blijft")
	player.global_position = Vector3(-0.15, 0.0, -4.8) # achter de noordmuur
	await _wait(ROOM_TIME)
	var pier: MeshInstance3D = shell.get_node("Structure/WallNorth/Pier6")
	check_equal(cut.cut_of(pier), 1.0, "noordmuur staat voor de speler")


func test_kijkt_mee_binnen_bereik() -> void:
	await _load()
	var watcher := AccidentView.new()
	watcher.linger_time = 1.8
	_level.add_child(watcher)
	await _go(Vector3(8.5, 0.0, 4.5))
	var kitchen := _room("Kantine")
	var point := kitchen.global_position
	var accident := _accident(point)
	accident.trigger(_victim(point))
	await _wait(0.45)
	check(watcher.is_watching(), "kijkt mee bij een ongeval dichtbij")
	check(_rig.global_position.distance_to(point) < _player.global_position.distance_to(point) - 1.0, "het beeld schuift erheen")
	check(_view.visibility_at(point) > 0.99, "de andere ruimte is even te zien")
	check(_view.visibility_at(_player.global_position) > 0.99, "de eigen ruimte ook nog")
	await _wait(3.5)
	check(not watcher.is_watching(), "stopt weer met kijken")
	check(_view.visibility_at(point) < 0.01, "de andere ruimte is weer donker")


func test_kijkt_niet_mee_buiten_bereik() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(_room("Kopieerruimte").global_position)
	var point := _room("Bewaking").global_position
	var accident := _accident(point)
	accident.trigger(_victim(point))
	var slowed := [false]
	for i in 60:
		await get_tree().process_frame
		slowed[0] = slowed[0] or watcher.is_watching() or Engine.time_scale != 1.0
	check_equal(accident.phase, Accident.Phase.DONE, "het ongeval is gebeurd")
	check(not slowed[0], "geen beeld of slow motion van ver weg")


func test_afgebroken_aanloop_laat_het_beeld_los() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(CORRIDOR)
	var accident := _accident(CORRIDOR + Vector3.RIGHT)
	accident.trigger(_victim(CORRIDOR))
	await _wait(0.1)
	check(watcher.is_watching(), "kijkt")
	accident.disarm()
	await _wait(0.4)
	check(not watcher.is_watching(), "kijkt niet meer")
	accident.arm()
	accident.trigger(_victim(CORRIDOR))
	await _wait(0.1)
	accident.free()
	await _wait(0.4)
	check(not watcher.is_watching(), "een verdwenen ongeval laat ook los")


func test_slow_motion_wordt_altijd_hersteld() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(CORRIDOR)
	var accident := _accident(CORRIDOR)
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	check_equal(Engine.time_scale, watcher.slow_scale, "slow motion bij de klap")
	await _wait(0.15)
	Events.accident_struck.emit(accident, [] as Array[Node3D]) # tweede klap eroverheen
	await _wait(0.5)
	check_equal(Engine.time_scale, 1.0, "na de klap")
	# Pauze
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	get_tree().paused = true
	await _wait(0.5)
	get_tree().paused = false
	check_equal(Engine.time_scale, 1.0, "tijdens pauze")
	# Herladen
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	_level.free()
	check_equal(Engine.time_scale, 1.0, "na het weghalen van het level")


func test_camera_schuift_opzij_voor_het_klembord() -> void:
	await _load()
	_rig.look_ahead = 0.0
	await _go(CORRIDOR)
	await _wait(1.2)
	var camera := get_viewport().get_camera_3d()
	var width := get_viewport().get_visible_rect().size.x
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.5) < 0.02, "eerst in het midden")
	_rig.set_side_offset(0.5)
	await _wait(1.5)
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.25) < 0.02, "midden in de linkerhelft")
	_rig.set_side_offset(0.0)
	await _wait(1.5)
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.5) < 0.02, "en weer terug")


## Het oude prototype gebruikt dezelfde camera. Reken mee zoals hij altijd deed.
func test_prototypekamers_houden_dezelfde_camera() -> void:
	for path in PuzzleLevel.ROOMS + ["res://levels/press_room.tscn", "res://levels/test_room.tscn"] as Array[String]:
		var level: Node3D = load(path).instantiate()
		var rig: CameraRig = level.get_node("CameraRig")
		rig.look_ahead = 0.0
		stage.add_child(level)
		await _frames(2)
		var camera: Camera3D = rig.get_node("Camera")
		if rig.overview:
			check(rig.global_position.is_equal_approx(rig.overview.global_position), "%s: begint bij het overzicht" % path)
			check(is_equal_approx(camera.size, rig.overview_size), "%s: overzichtsmaat" % path)
		rig.set("_overview_left", 0.0)
		var follow: Vector3 = rig.get("_follow")
		var point := rig.target.global_position + Vector3(3.0, 0.0, 1.0)
		rig.watch(point, 100.0)
		rig.set_process(false)
		for i in 90:
			rig._process(1.0 / 60.0)
			var goal := rig.target.get_global_transform_interpolated().origin.lerp(Vector3(point.x, 0.0, point.z), rig.watch_weight)
			follow = follow.lerp(goal, 1.0 - exp(-rig.follow_speed / 60.0))
		check(rig.global_position.distance_to(follow) < 0.01, "%s: volgt anders" % path)
		check(is_equal_approx(camera.size, rig.get("_close_size")), "%s: zoomt niet in" % path)
		check_equal(camera.h_offset, 0.0, "%s: beeld opzij" % path)
		level.queue_free()
		await _frames(2)
