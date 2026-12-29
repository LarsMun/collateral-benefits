extends TestCase
## Following along: showing rooms, sinking walls, accidents and the camera itself.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const SHELL := preload("res://office/look/open_office_shell.tscn")
const CORRIDOR := Vector3(0.0, 0.0, 2.4)
const ROOM_TIME := 0.6

var _level: Node3D
var _player: Node3D
var _rig: CameraRig
var _view: RoomView


## overview_left: how long the overview still lasts.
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


## A victim that can only die.
func _victim(point: Vector3) -> Node3D:
	var body := Node3D.new()
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	stage.add_child(body)
	body.global_position = point
	return body


func test_picks_the_right_one_in_every_room() -> void:
	await _load()
	var changes := []
	_view.room_changed.connect(func(room: OfficeRoom) -> void: changes.append(room))
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		await _go(room.global_position)
		check_equal(_view.current, room, "room of the player")
		check(_view.visibility_at(room.global_position) > 0.99, "%s is not visible" % room.name)
		for other: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
			if other != room:
				check(_view.visibility_at(other.global_position) < 0.01,
						"%s visible from %s" % [other.name, room.name])
		check(_view.visibility_at(CORRIDOR) < 0.01, "corridor visible from %s" % room.name)
	await _go(CORRIDOR)
	check_equal(_view.current, null, "the corridor")
	check(_view.visibility_at(CORRIDOR) > 0.99, "the corridor is visible")
	check_equal(changes.size(), 10, "number of changes")


func test_transition_is_smooth_and_stable_on_the_threshold() -> void:
	await _load()
	await _go(Vector3(8.5, 0.0, 4.0))
	var kitchen := _room("Canteen").global_position
	_player.global_position = Vector3(8.5, 0.0, 6.1)
	await _wait(0.2)
	check_equal(_view.current, null, "not switched yet on the threshold")
	_player.global_position = Vector3(8.5, 0.0, 6.6)
	await _wait(0.15)
	var halfway := _view.visibility_at(kitchen)
	check(halfway > 0.1 and halfway < 0.9, "halfway through the transition, got %s" % halfway)
	await _wait(0.4)
	check(_view.visibility_at(kitchen) > 0.99, "overgang is af")


func test_staff_only_in_the_own_room() -> void:
	await _load()
	var tester: Person = PERSON.instantiate()
	_level.add_child(tester)
	tester.process_mode = Node.PROCESS_MODE_DISABLED
	tester.global_position = _room("Canteen").global_position
	await _go(CORRIDOR)
	check(not tester.look.visible, "colleague in the canteen should be invisible")
	check(tester.visible, "the person itself stays on")
	await _go(_room("Canteen").global_position + Vector3.RIGHT)
	check(tester.look.visible, "colleague in the same room is visible")
	await _go(CORRIDOR)
	_view.queue_free()
	await _frames(2)
	check(tester.look.visible, "without RoomView everyone is visible again")


func test_overview_shows_everything() -> void:
	await _load(0.5)
	check(_rig.in_overview(), "starts with overview")
	for room: OfficeRoom in get_tree().get_nodes_in_group("rooms"):
		check(_view.visibility_at(room.global_position) > 0.99, "%s belongs in the overview" % room.name)
	await _wait(0.2)
	check_equal(_view.cutaway.cut_of(_level.get_node("Rooms/ServerRoom/Furniture/Rack1/Rack")), 0.0, "furniture stays in the overview")
	await _wait(1.2)
	check(_view.visibility_at(_room("Canteen").global_position) < 0.01, "then only the own room")


func test_walls_sink_but_collisions_and_shadow_stay() -> void:
	await _load()
	await _go(_room("Canteen").global_position)
	var cut := _view.cutaway
	var south := _wall("CanteenSouth")
	check_equal(cut.cut_of(south), 1.0, "south wall of the canteen sinks")
	check_equal(cut.cut_of(_wall("CanteenNorth2")), 0.0, "north wall of the canteen stays")
	check_equal(south.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "only shadow")
	var query := PhysicsRayQueryParameters3D.create(Vector3(4, 1, 10), Vector3(4, 1, 16), 1)
	check(not south.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "wall still collides")
	await _go(CORRIDOR)
	check_equal(cut.cut_of(_wall("CanteenNorth2")), 1.0, "that wall does stand in front of the corridor")
	await _go(_room("ServerRoom").global_position)
	await _wait(0.6)
	check_equal(cut.cut_of(south), 0.0, "south wall is up again")
	check_equal(south.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "and is visible again")


## From head and chest there may be no opaque block towards the camera.
func test_nothing_hides_the_player() -> void:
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
					check(_view.cutaway.cut_of(box) >= Cutaway.GHOST, "%s hides the player at %s" % [box.name, point])


func test_also_works_with_the_open_office_shell() -> void:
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
	check_equal(cut.cut_of(shell.get_node("Structure/WallSouth/Mesh1")), 1.0, "south wall sinks")
	check_equal(cut.cut_of(shell.get_node("Structure/WallNorth/Header")), 0.0, "north wall stays")
	check_equal(cut.cut_of(shell.get_node("AiScreen/Casing")), 0.0, "screen stays")
	player.global_position = Vector3(-0.15, 0.0, -4.8) # behind the north wall
	await _wait(ROOM_TIME)
	var pier: MeshInstance3D = shell.get_node("Structure/WallNorth/Pier6")
	check_equal(cut.cut_of(pier), 1.0, "north wall stands in front of the player")


func test_watches_within_range() -> void:
	await _load()
	var watcher := AccidentView.new()
	watcher.linger_time = 1.8
	_level.add_child(watcher)
	await _go(Vector3(8.5, 0.0, 4.5))
	var kitchen := _room("Canteen")
	var point := kitchen.global_position
	var accident := _accident(point)
	accident.trigger(_victim(point))
	await _wait(0.45)
	check(watcher.is_watching(), "watches an accident nearby")
	check(_rig.global_position.distance_to(point) < _player.global_position.distance_to(point) - 1.0, "the view moves there")
	check(_view.visibility_at(point) > 0.99, "the other room is briefly visible")
	check(_view.visibility_at(_player.global_position) > 0.99, "the own room as well")
	await _wait(3.5)
	check(not watcher.is_watching(), "stops watching again")
	check(_view.visibility_at(point) < 0.01, "the other room is dark again")


func test_does_not_watch_out_of_range() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(_room("CopyRoom").global_position)
	var point := _room("Security").global_position
	var accident := _accident(point)
	accident.trigger(_victim(point))
	var slowed := [false]
	for i in 60:
		await get_tree().process_frame
		slowed[0] = slowed[0] or watcher.is_watching() or Engine.time_scale != 1.0
	check_equal(accident.phase, Accident.Phase.DONE, "the accident has happened")
	check(not slowed[0], "no view or slow motion from far away")


func test_aborted_run_up_releases_the_view() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(CORRIDOR)
	var accident := _accident(CORRIDOR + Vector3.RIGHT)
	accident.trigger(_victim(CORRIDOR))
	await _wait(0.1)
	check(watcher.is_watching(), "watches")
	accident.disarm()
	await _wait(0.4)
	check(not watcher.is_watching(), "no longer watches")
	accident.arm()
	accident.trigger(_victim(CORRIDOR))
	await _wait(0.1)
	accident.free()
	await _wait(0.4)
	check(not watcher.is_watching(), "a vanished accident also lets go")


func test_slow_motion_is_always_restored() -> void:
	await _load()
	var watcher := AccidentView.new()
	_level.add_child(watcher)
	await _go(CORRIDOR)
	var accident := _accident(CORRIDOR)
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	check_equal(Engine.time_scale, watcher.slow_scale, "slow motion at the blow")
	await _wait(0.15)
	Events.accident_struck.emit(accident, [] as Array[Node3D]) # second blow on top
	await _wait(0.5)
	check_equal(Engine.time_scale, 1.0, "after the blow")
	# Pauze
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	get_tree().paused = true
	await _wait(0.5)
	get_tree().paused = false
	check_equal(Engine.time_scale, 1.0, "during pause")
	# Herladen
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	_level.free()
	check_equal(Engine.time_scale, 1.0, "after removing the level")


func test_camera_moves_aside_for_the_clipboard() -> void:
	await _load()
	_rig.look_ahead = 0.0
	await _go(CORRIDOR)
	await _wait(1.2)
	var camera := get_viewport().get_camera_3d()
	var width := get_viewport().get_visible_rect().size.x
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.5) < 0.02, "first in the middle")
	_rig.set_side_offset(0.5)
	await _wait(1.5)
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.25) < 0.02, "in the middle of the left half")
	_rig.set_side_offset(0.0)
	await _wait(1.5)
	check(absf(camera.unproject_position(CORRIDOR).x / width - 0.5) < 0.02, "and back again")
