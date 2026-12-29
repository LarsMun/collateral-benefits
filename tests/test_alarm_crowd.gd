extends TestCase
## Fire alarm and crowd: everyone walks away and comes back again.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _alarm: FireAlarm
var _office: OfficeRoom


func _start(staff_seed: int) -> void:
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(_level.get_node("Assignment") as Assignment).random_seed = staff_seed
	stage.add_child(_level)
	await until(func() -> bool: return _staff().size() >= 13, 10.0)
	_alarm = get_tree().get_first_node_in_group("fire_alarm")
	_office = _level.get_node("Floor/Rooms/OpenOffice")
	pocket_pencil(get_tree().get_first_node_in_group("player"))
	await until(func() -> bool: return Routine.of(_staff()[0])._has_paths(), 10.0)


func _staff() -> Array[Person]:
	var result: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if not person.health.is_dead:
			result.append(person)
	return result


func _with_job(job: StaffProfile.Job) -> Person:
	for person in _staff():
		if person.profile.job == job:
			return person
	return null


func _is_empty() -> bool:
	return ChairSabotage.is_deserted(_office)


## Everyone must really have been busy with something again within this time.
func _check_back_to_work(seconds: float) -> void:
	var busy: Dictionary[Person, bool] = {}
	await until(func() -> bool:
		for person in _staff():
			if person.controller is Routine and Routine.of(person).state == Routine.State.BUSY:
				busy[person] = true
		return busy.size() >= _staff().size(), seconds)
	for person in _staff():
		check(busy.has(person), "%s does not come back (%s, %s)" % [person.name, person.global_position, person.controller])
		check(is_equal_approx(person.walk_speed, Routine.of(person)._base_speed), "%s walks normally again" % person.name)


func _run_alarm(staff_seed: int) -> void:
	await _start(staff_seed)
	await steps(120)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var point: AlarmSabotage = _alarm.get_child(1).get_node("Sabotage")
	check(point.can_be_done_by(player), "call point works")
	check(point.perform(player), "glass broken")
	check(not point.perform(player), "no second time")
	check_equal(point.blocked_reason(player), Texts.one("BLOCKED_ALARM"), "message at the call point")
	check(await until(_is_empty, 20.0), "open office empty within 20 s")
	await until(func() -> bool: return _alarm._age > 38.0, 40.0)
	check_equal(_alarm.gathering().arrived_count(), _staff().size(), "everyone at the assembly point")
	check(_is_empty(), "open office still empty")
	for person in _staff():
		check(person.global_position.distance_to(_alarm.assembly_point()) < 5.0 \
				and OfficeRoom.at(get_tree(), person.global_position) == null, "%s stands at the lifts" % person.name)
	await until(func() -> bool: return _alarm.state == FireAlarm.State.OUT_OF_ORDER, 10.0)
	check(not point.can_be_done_by(player), Texts.one("BLOCKED_ALARM"))
	await _check_back_to_work(60.0)
	check(not _alarm.gathering().is_active(), "nobody lingers")
	check(await until(func() -> bool: return point.can_be_done_by(player), 95.0), "in use again after 90 s")


func test_alarm() -> void:
	await _run_alarm(11)


func test_alarm_other_crew() -> void:
	await _run_alarm(7)


func test_call_points_hang_on_a_reachable_wall() -> void:
	await _start(11)
	var space := _level.get_world_3d().direct_space_state
	var map := _level.get_world_3d().navigation_map
	var points := _alarm.get_children().filter(func(node: Node) -> bool: return node.has_node("Sabotage"))
	check_equal(points.size(), 2, "two call points")
	for point: Node3D in points:
		var front := point.global_basis.z
		var ray := PhysicsRayQueryParameters3D.create(point.global_position + front * 0.3, point.global_position - front * 0.1, 1)
		var hit := space.intersect_ray(ray)
		check(not hit.is_empty() and hit.position.distance_to(point.global_position) < 0.03, "wall behind the call point")
		var stand := point.global_position + front * 0.7
		stand.y = 0.0
		check(Reach.flat_distance(NavigationServer3D.map_get_closest_point(map, stand), stand) < 0.15, "you can stand in front of it")
		check(OfficeRoom.at(get_tree(), stand) == null, "in the corridor")


func test_nobody_stands_in_a_doorway() -> void:
	await _start(11)
	await until(func() -> bool: return not Gathering.places_around(get_tree(), _alarm.assembly_point(), 13, 0.5).is_empty(), 10.0)
	var places := Gathering.places_around(get_tree(), _alarm.assembly_point(), 13, 0.5)
	check_equal(places.size(), 13, "a place for everyone")
	var map := _level.get_world_3d().navigation_map
	for place in places:
		for spot: Spot in get_tree().get_nodes_in_group("spots"):
			if OfficeRoom.at(get_tree(), spot.global_position) == null:
				continue
			# Where the route inside crosses the threshold, it must be clear.
			var path := NavigationServer3D.map_get_path(map, place, spot.global_position, true)
			for i in range(1, path.size()):
				if OfficeRoom.at(get_tree(), path[i - 1]) == null and OfficeRoom.at(get_tree(), path[i]) != null:
					var door := path[i - 1]
					for part in 20:
						door = path[i - 1].lerp(path[i], part / 20.0)
						if OfficeRoom.at(get_tree(), door) != null:
							break
					check(Reach.flat_distance(place, door) > 1.0, "%s stands in the door at %s" % [place, door])


## The handyman leaves his toolbox and picks it up again afterwards.
func _run_handyman(call_away: Callable, is_over: Callable) -> void:
	await _start(11)
	var handyman := _with_job(StaffProfile.Job.HANDYMAN)
	var box: Toolbox = get_tree().get_first_node_in_group("toolboxes")
	check(await until(func() -> bool: return not box.is_carried(), 60.0), "toolbox is put down")
	await steps(30)
	var place := box.global_position
	call_away.call()
	await steps(300)
	check(handyman.controller is Gathering, "he goes along")
	check(not box.is_carried() and box.global_position.distance_to(place) < 0.1, "the toolbox stays")
	check(await until(is_over, 60.0), "over")
	check(await until(func() -> bool: return box.carrier == handyman, 60.0), "he picks up his toolbox again")


func test_handyman_and_the_alarm() -> void:
	await _run_handyman(func() -> void: _alarm.ring(),
			func() -> bool: return _alarm.state != FireAlarm.State.RINGING)


func test_handyman_and_the_crowd() -> void:
	await _run_handyman(func() -> void: _strike("CopyRoom/Furniture/Copier", "CopierAccident"),
			func() -> bool: return not _crowd().is_active())


func test_who_is_doing_something_else_does_not_go_along() -> void:
	await _start(11)
	var busy := _staff()[0]
	var other := Node.new()
	stage.add_child(other)
	busy.take_control(other, 10)
	_alarm.ring()
	await steps(120)
	check(busy.controller == other, "accident keeps him")
	busy.release_control(other)
	await steps(40)
	check(busy.controller == _alarm.gathering(), "then he joins")


# --- Crowd ---

func _strike(furniture: String, accident_name: String,
		job := StaffProfile.Job.CLEANER) -> Node3D:
	var accident: Accident = _level.get_node("Floor/Rooms/" + furniture + "/" + accident_name)
	var victims: Array[Node3D] = [_with_job(job)]
	victims[0].global_position = accident.global_position + Vector3(0, 0, 1.0)
	victims[0].health.take_damage(INF, accident.cause)
	Events.accident_struck.emit(accident, victims)
	return accident


func _crowd() -> Crowd:
	return _level.get_node("Round").get_children().filter(func(node: Node) -> bool: return node is Crowd)[0]


func _run_crowd(staff_seed: int, furniture: String, accident_name: String) -> void:
	await _start(staff_seed)
	await steps(120)
	var accident := _strike(furniture, accident_name)
	check(_crowd().is_active(), "commotion")
	check(await until(_is_empty, 20.0), "open office empties")
	check(await until(func() -> bool: return _crowd().arrived_count() >= 6, 15.0), "a circle forms")
	for person in _crowd().guests():
		if _crowd()._guests[person].has_arrived:
			var distance := Reach.flat_distance(person.global_position, accident.global_position)
			check(distance > 1.0 and distance < 5.5, "%s stands at %.1f m" % [person.name, distance])
	check(await until(func() -> bool: return not _crowd().is_active(), 45.0), "the crowd disperses")
	await _check_back_to_work(60.0)


func test_crowd_in_the_copy_room() -> void:
	await _run_crowd(11, "CopyRoom/Furniture/Copier", "CopierAccident")


func test_crowd_in_the_canteen() -> void:
	await _run_crowd(7, "Canteen/Furniture/CoffeeMachine", "CoffeeAccident")


func test_pencil_is_quiet_and_one_at_a_time() -> void:
	await _start(11)
	var quiet := Accident.new()
	quiet.cause = &"pencil"
	stage.add_child(quiet)
	var victims: Array[Node3D] = [_staff()[0]]
	Events.accident_struck.emit(quiet, victims)
	check(not _crowd().is_active(), "pencil makes no noise")
	_strike("CopyRoom/Furniture/Copier", "CopierAccident")
	var before := _crowd().guests()
	_strike("Canteen/Furniture/CoffeeMachine", "CoffeeAccident", StaffProfile.Job.GUARD)
	check_equal(_crowd().guests(), before, "no second crowd")
