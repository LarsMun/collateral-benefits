extends TestCase
## Getting caught: witnesses, reassuring, alarm and security.

const PERSON := preload("res://people/person.tscn")
const CONSULTANT := preload("res://player/consultant.tscn")
const FLOOR := preload("res://office/office_floor.tscn")

var _log: Array[StringName] = []
var _player: Consultant
var _sabotage: Sabotage


func _ready() -> void:
	PeopleEvents.person_alarmed.connect(func(_p: Person) -> void: _log.append(&"alarmed"))
	PeopleEvents.person_calmed.connect(func(_p: Person) -> void: _log.append(&"calmed"))
	PeopleEvents.alarm_raised.connect(func(_p: Person) -> void: _log.append(&"raised"))
	PeopleEvents.alarm_cleared.connect(func() -> void: _log.append(&"cleared"))


# --- Helpers ---

func _setup(player_at: Vector3) -> void:
	add_floor(80.0)
	_add_routes(39.0)
	_add_player(player_at)
	_begin()


func _begin() -> void:
	_log.clear()
	_sabotage = Sabotage.new()
	stage.add_child(_sabotage)


## Flat field to walk across.
func _add_routes(half: float) -> void:
	var region := NavigationRegion3D.new()
	var routes := NavigationMesh.new()
	routes.vertices = PackedVector3Array([Vector3(-half, 0.5, -half), Vector3(half, 0.5, -half),
			Vector3(half, 0.5, half), Vector3(-half, 0.5, half)])
	routes.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = routes
	stage.add_child(region)
	# Just like in world/navigation.gd: otherwise the map hangs for the next test.
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(), false)


## The player, without keys and camera. The test moves him itself.
func _add_player(at: Vector3) -> void:
	_player = CONSULTANT.instantiate()
	_player.position = at
	stage.add_child(_player)
	_player.set_physics_process(false)
	_player.health.damaged.connect(func(_amount: float) -> void: _log.append(&"hit"))


## Someone at a spot, looking at a point.
func _add_person(at: Vector3, looks_at: Vector3, job := StaffProfile.Job.EMPLOYEE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	var offset := looks_at - at
	person.rotation.y = atan2(-offset.x, -offset.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	stage.add_child(person)
	Watcher.attach_to(person)
	return person


func _add_guard_spot(at: Vector3) -> void:
	var spot := Spot.new()
	spot.kind = Spot.Kind.GUARD
	spot.position = at
	stage.add_child(spot)


func _add_block(at: Vector3, size: Vector3, layer: int = 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = at + Vector3.UP * size.y / 2.0
	stage.add_child(body)


func _sabotage_for(seconds: float) -> void:
	Events.sabotage_started.emit(_sabotage, _player)
	await steps(roundi(seconds * 60.0))
	Events.sabotage_stopped.emit(_sabotage, _player)


func _logged(what: StringName) -> Callable:
	return func() -> bool: return _log.has(what)


## Makes the player walk himself at his own speed, along fixed points.
func _walk_player(points: Array[Vector3]) -> void:
	for point in points:
		while _player.global_position.distance_to(point) > 0.05 and not _log.has(&"hit"):
			_player.global_position = _player.global_position.move_toward(
					point, _player.speed * Consultant.HURRY / 60.0)
			await get_tree().physics_frame


# --- Seeing ---

func test_player_is_in_the_group_player() -> void:
	_setup(Vector3.ZERO)
	check(_player.is_in_group("player"), "consultant belongs in the group player")


func test_sees_sabotage_right_in_front() -> void:
	_setup(Vector3(0, 0, -4))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(_log.has(&"alarmed"), "he sees it")
	check(person.controller == Watcher.of(person), "fright takes over control")


func test_walking_around_is_not_suspicious() -> void:
	_setup(Vector3(0, 0, -2))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(120)
	check_equal(Watcher.of(person).suspicion, 0.0, "no suspicion without sabotage")
	check(_log.is_empty(), "no reports")


func test_with_his_back_too_far_or_behind_a_wall_he_sees_nothing() -> void:
	_setup(Vector3(0, 0, -4))
	_add_person(Vector3(0, 0, -6), Vector3(0, 0, -20)) # back to the player
	_add_person(Vector3(0, 0, 6), Vector3(0, 0, -4)) # ten metres away
	_add_person(Vector3(5, 0, -4), Vector3(0, 0, -4)) # behind the wall
	_add_block(Vector3(3, 0, -4), Vector3(0.3, 1.3, 4))
	_add_person(Vector3(-5, 0, -4), Vector3(0, 0, -4)) # behind a whiteboard
	_add_block(Vector3(-3, 0, -4), Vector3(0.5, 1.8, 2), 4)
	await steps(5)
	await _sabotage_for(2.0)
	Events.sabotage_performed.emit(_sabotage, _player)
	await steps(5)
	check(_log.is_empty(), "nobody can see this, got %s" % [_log])


func test_low_furniture_does_not_block() -> void:
	_setup(Vector3(0, 0, -4))
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	_add_block(Vector3(0, 0, -2), Vector3(2, 1.2, 0.1), 4)
	await steps(5)
	await _sabotage_for(1.0)
	check(_log.has(&"alarmed"), "over a desk screen you see everything")


func test_other_room_does_not_count() -> void:
	_setup(Vector3(0, 0, -4))
	var room := Room.new()
	room.position = Vector3(0, 0, -5)
	room.size = Vector2(6, 6)
	stage.add_child(room)
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.5)
	check(_log.is_empty(), "from the corridor he does not look inside")


func test_stopping_in_time_gives_no_alarm() -> void:
	_setup(Vector3(0, 0, -5))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(0.25)
	check(Watcher.of(person).suspicion > 0.2, "suspicion rose")
	await steps(120)
	check_equal(Watcher.of(person).suspicion, 0.0, "suspicion fades again")
	check(_log.is_empty(), "no alarm")


func test_close_goes_faster() -> void:
	_setup(Vector3(0, 0, -4))
	var near := _add_person(Vector3(0, 0, -2.5), Vector3(0, 0, -4))
	var far := _add_person(Vector3(0, 0, 4), Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(0.2)
	check(Watcher.of(near).suspicion > Watcher.of(far).suspicion * 1.3, "faster up close")


# --- Alarm and reassuring ---

func test_witness_runs_to_security_and_raises_alarm() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(30, 0, 30))
	_add_guard_spot(Vector3(0, 0, 8))
	_add_person(Vector3(2, 0, 9), Vector3(2, 0, 20), StaffProfile.Job.GUARD)
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(not _log.has(&"raised"), "first still running")
	check(await until(_logged(&"raised"), 10.0), "alarm at security")
	check(person.global_position.distance_to(Vector3(0, 0, 8)) < 1.0, "nearest spot")
	check(GuardDuty.any_active(get_tree()), "guard takes action")
	check(await until(func() -> bool: return person.controller == null, 5.0), "free again afterwards")
	check_equal(person.walk_speed, 1.6, "and at normal speed")


func test_calming_works_once() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 25))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	var witness: Witness = Watcher.of(person)
	await steps(5)
	check(not witness.can_be_calmed_by(_player), "nothing going on")
	await _sabotage_for(1.0)
	check(not witness.calm(_player), "too far away")
	_player.global_position = person.global_position + Vector3(0, 0, -1.2)
	check(get_tree().get_nodes_in_group("witnesses").has(witness), "findable in the group")
	check(witness.calm(_player), "he believes it")
	check_equal(_log, [&"alarmed", &"calmed"] as Array[StringName], "signals")
	check(await until(func() -> bool: return person.controller == null, 5.0), "free again afterwards")
	person.rotation.y = 0.0
	await steps(60)
	person.rotation.y = 0.0
	await _sabotage_for(1.0)
	check_equal(_log.count(&"alarmed"), 2, "he catches the player again")
	check(not witness.can_be_calmed_by(_player), "second time fails")
	check(not witness.calm(_player), "not even when insisting")
	check(await until(_logged(&"raised"), 20.0), "alarm still follows")


func test_death_on_the_way_gives_no_alarm() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 10))
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	await steps(90)
	person.health.take_damage(INF, &"test")
	await steps(400)
	check_equal(_log, [&"alarmed"] as Array[StringName], "no more reports")


func test_without_living_guard_the_alarm_lapses() -> void:
	_setup(Vector3(0, 0, -4))
	_add_guard_spot(Vector3(0, 0, 4))
	var guard := _add_person(Vector3(2, 0, 30), Vector3(2, 0, 40), StaffProfile.Job.GUARD)
	guard.health.take_damage(INF, &"test")
	_add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	await _sabotage_for(1.0)
	check(await until(_logged(&"cleared"), 15.0), "alarm lapses")
	check(_log.has(&"raised"), "there was a report")
	check(not _log.has(&"hit"), "nobody came")


func test_dead_person_makes_nervous_but_player_not_suspicious() -> void:
	_setup(Vector3(1, 0, -4))
	var victim := _add_person(Vector3(0, 0, -4), Vector3.ZERO)
	var person := _add_person(Vector3.ZERO, Vector3(0, 0, -4))
	await steps(5)
	victim.health.take_damage(INF, &"test")
	check(await until(func() -> bool: return person.controller != null, 2.0), "is startled")
	check(await until(func() -> bool: return person.controller == null, 4.0), "and carries on")
	check(Watcher.of(person).nervous, "is more nervous now")
	check(_log.is_empty(), "no report about the player")


# --- Security ---

func test_guard_hits_standing_player() -> void:
	_setup(Vector3(0, 0, -4))
	var guard := _add_person(Vector3(0, 0, 12), Vector3(0, 0, 20), StaffProfile.Job.GUARD)
	PeopleEvents.alarm_raised.emit(null)
	check(guard.walk_speed > 1.6 and guard.walk_speed < _player.speed * Consultant.HURRY, "faster than walking, slower than the player")
	check(await until(_logged(&"hit"), 15.0), "hit")
	check(guard.global_position.distance_to(_player.global_position) <= 1.8, "close by")
	check_equal(_player.health.last_cause, &"baton", "with his baton")


func test_guard_who_sees_it_himself_goes_at_once() -> void:
	_setup(Vector3(0, 0, -7))
	_add_person(Vector3.ZERO, Vector3(0, 0, -4), StaffProfile.Job.GUARD)
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(_log, [&"raised"] as Array[StringName], "alarm without intermediary")
	check(await until(_logged(&"hit"), 6.0), "hit")


func test_dead_guard_ends_alarm() -> void:
	_setup(Vector3(0, 0, -20))
	var guard := _add_person(Vector3.ZERO, Vector3(0, 0, 20), StaffProfile.Job.GUARD)
	PeopleEvents.alarm_raised.emit(null)
	await steps(30)
	guard.health.take_damage(INF, &"test")
	check(_log.has(&"cleared"), "alarm over")


func test_loss_of_sight_ends_with_alarm_cleared() -> void:
	_setup(Vector3(0, 0, -4))
	var guard := _add_person(Vector3(0, 0, 4), Vector3(0, 0, -4), StaffProfile.Job.GUARD)
	PeopleEvents.alarm_raised.emit(null)
	await steps(20)
	check_equal((Watcher.of(guard) as GuardDuty).state, GuardDuty.State.CHASE, "sees him")
	# Out of sight, behind tall screens.
	_player.global_position = Vector3(20, 0, 20)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		_add_block(_player.global_position + side * 1.5,
				Vector3(0.2, 1.8, 3.2) if side.z == 0.0 else Vector3(3.2, 1.8, 0.2), 4)
	await steps(20 * 60) # he first walks to where he expects the player
	check(not _log.has(&"cleared"), "still searching")
	check(await until(_logged(&"cleared"), 10.0), "gives up")
	check(guard.controller == null and guard.walk_speed == 1.6, "back at work as usual")


# --- On the floor ---

func _load_office() -> void:
	var before := Node.get_orphan_node_ids()
	var level: Node3D = FLOOR.instantiate()
	before.append(level.get_instance_id())
	level.set_script(null)
	free_unused(level.get_node("Player"), before)
	free_unused(level.get_node("CameraRig"), before)
	stage.add_child(level)
	var region: NavigationRegion3D = level.get_node("Navigation")
	check(await until(func() -> bool:
		return NavigationServer3D.map_get_path(region.get_navigation_map(),
				Vector3(-16, 0, -7), Vector3(17, 0, 4), true).size() > 2, 10.0), "walk routes")


func test_office_from_witness_to_guard() -> void:
	await _load_office()
	_add_player(Vector3(-8, 0, -10.6))
	_begin()
	var guard_at := Spot.of_kind(get_tree(), Spot.Kind.GUARD)[0].global_position
	_add_person(guard_at, guard_at + Vector3.FORWARD, StaffProfile.Job.GUARD)
	var person := _add_person(Vector3(-3, 0, -10.6), _player.position)
	_add_person(Vector3(-8, 0, -5), _player.position) # corridor, behind the wall
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(_log.count(&"alarmed"), 1, "only whoever stands in the open office")
	check(await until(_logged(&"raised"), 30.0), "witness fetches security")
	var room := Room.at(get_tree(), person.global_position)
	check(room != null and room.name == &"Security", "he stands at security")
	check(await until(_logged(&"hit"), 40.0), "guard hits the standing player")


func test_office_escaping_is_possible() -> void:
	await _load_office()
	_add_player(Vector3(-2, 0, 4.8))
	_begin()
	var guard := _add_person(Vector3(2, 0, 4.8), Vector3(-2, 0, 4.8), StaffProfile.Job.GUARD)
	await steps(5)
	await _sabotage_for(0.7)
	check(_log.has(&"raised"), "guard saw it")
	# Around the core and then far away into a room. Not a full loop: then he
	# walks into the arms of the panting guard from behind.
	var route: Array[Vector3] = [Vector3(-10.8, 0, 4.8), Vector3(-10.8, 0, -4.8)]
	var hideout := Spot.of_kind(get_tree(), Spot.Kind.SMOKE)[0].global_position
	for point in NavigationServer3D.map_get_path(
			guard.agent.get_navigation_map(), route[-1], hideout, true):
		route.append(Vector3(point.x, 0.0, point.z))
	await _walk_player(route)
	check(not _log.has(&"hit"), "not hit while running")
	var gap := guard.global_position.distance_to(_player.global_position)
	check(gap > 8.0, "lead was %.1f" % gap)
	check(await until(_logged(&"cleared"), 60.0), "guard gives up")
	check(not _log.has(&"hit"), "escaped")


func test_office_staying_out_of_sight_clears_the_alarm() -> void:
	await _load_office()
	_add_player(Vector3(-17, 0, 2))
	_begin()
	var at := Vector3(8, 0, -8)
	var witness := _add_person(at, Vector3(8, 0, -13))
	Watcher.of(witness).seen_at = Vector3(7, 0, -8)
	_add_person(Vector3(11, 0, -4.5), Vector3(11, 0, 5), StaffProfile.Job.GUARD)
	seed(4)
	PeopleEvents.alarm_raised.emit(witness)
	check(await until(_logged(&"cleared"), 30.0), "search ends")
	check(not _log.has(&"hit"), "player was far away")
