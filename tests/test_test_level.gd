extends TestCase
## The test level: two rooms, three people, one workstation, a coffee machine and
## a lift, put together from scenes and data only. Played from start to end.

const LEVEL := preload("res://levels/test_level/test_level.tscn")
const FOLDER := "res://levels/test_level/"

var _level: Node3D
var _round: OfficeRound
var _player: Consultant


func _start(time_scale: float = 4.0) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	var spawner := _level.get_node("Staff") as StaffSpawner
	spawner.staff_seed = 7
	spawner.time_scale = time_scale
	(_level.get_node("Assignment") as Assignment).random_seed = 3
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return not _round.assignment.targets.is_empty(), 10.0)
	await steps(10)
	_player = get_tree().get_first_node_in_group("player")
	pocket_pencil(_player)


func _staff() -> Array[Person]:
	var result: Array[Person] = []
	result.assign(get_tree().get_nodes_in_group("staff"))
	return result


func _blind_everyone() -> void:
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED


func test_has_no_code_of_its_own() -> void:
	var files := DirAccess.get_files_at(FOLDER)
	check(files.size() >= 2, "the level and its staff list are there")
	for file in files:
		check(file.get_extension() in ["tscn", "tres"], "only scenes and data: " + file)


func test_three_people_who_keep_busy() -> void:
	await _start()
	var staff := _staff()
	check_equal(staff.size(), 3, "three people")
	var roles: Array[StaffRole] = []
	for person in staff:
		roles.append(person.profile.role)
	check(Roles.EMPLOYEE in roles and Roles.GUARD in roles and Roles.CLEANER in roles,
			"an employee, a guard and a cleaner")
	var starts: Dictionary[Person, Vector3] = {}
	var seen: Dictionary[Person, Dictionary] = {}
	for person in staff:
		starts[person] = person.global_position
		seen[person] = {Routine.of(person).activity: true}
		Routine.of(person).activity_changed.connect(func(activity: StringName) -> void:
			seen[person][activity] = true)
	var busy := func() -> bool:
		return staff.all(func(person: Person) -> bool:
			return seen[person].size() >= 3 and person.global_position.distance_to(starts[person]) > 1.0)
	check(await until(busy, 90.0), "everyone walks to at least two other things: %s" % [seen.values()])
	for person in staff:
		check(not person.health.is_dead, "%s is alive" % person.display_name)


func test_only_what_is_possible_here() -> void:
	await _start()
	var causes: Array[StringName] = []
	for plan in _round.plans:
		causes.append(plan.cause)
	# No handyman, no server room, no copier, window, bucket or cake.
	check_equal(causes, [&"coffee"] as Array[StringName], "only the coffee machine takes part")
	var desk := get_tree().get_first_node_in_group("workstations") as Workstation
	check(desk.get_node_or_null("ChairAccident") == null, "no chair accident without a wrench")
	check(desk.get_node_or_null("ComputerAccident") == null, "no computer accident without a server room")
	check(not _level.has_node("PatchPanel"), "no patch panel")
	check(_level.has_node("LiftExit"), "the lift is the exit")


## Steers the player with the movement keys along a walk path to `point`.
func _walk_to(point: Vector3, max_seconds: float = 40.0) -> bool:
	var map := _player.get_world_3d().navigation_map
	var goal := NavigationServer3D.map_get_closest_point(map, point)
	var from := NavigationServer3D.map_get_closest_point(map, _player.global_position)
	var path := NavigationServer3D.map_get_path(map, from, goal, true)
	var corner := 0
	var frames := int(max_seconds * Engine.physics_ticks_per_second)
	while frames > 0:
		frames -= 1
		var here := Vector3(_player.global_position.x, 0, _player.global_position.z)
		while corner < path.size() and here.distance_to(Vector3(path[corner].x, 0, path[corner].z)) < 0.25:
			corner += 1
		if corner >= path.size():
			break
		var direction := (Vector3(path[corner].x, 0, path[corner].z) - here).normalized()
		var camera := get_viewport().get_camera_3d()
		var yaw := camera.global_rotation.y if camera != null else 0.0
		var keys := direction.rotated(Vector3.UP, -yaw)
		_steer(keys.x, keys.z)
		await get_tree().physics_frame
	_steer(0.0, 0.0)
	await steps(10)
	return Reach.flat_distance(_player.global_position, goal) < 0.4


func _steer(x: float, y: float) -> void:
	for pair: Array in [["move_right", x], ["move_left", -x], ["move_down", y], ["move_up", -y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


## Walks there, checks that the pencil offers `target`, and holds E until it is done.
func _use(target: Sabotage, from: Vector3) -> bool:
	check(await _walk_to(from), "walked to %s" % target.name)
	var offered := _player.pencil.prompt.begins_with(Texts.one(target.label))
	check(offered and _player.pencil.prompt == Texts.one(target.label),
			"prompt at %s: %s" % [target.name, _player.pencil.prompt])
	if not offered:
		return false
	var hit := [false]
	target.performed.connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("interact")
	await until(func() -> bool: return hit[0], 4.0)
	Input.action_release("interact")
	await steps(10)
	return hit[0]


## In front of the coffee machine, `side` to the right.
func _before(coffee: CoffeeAccident, target: Node3D, side: float) -> Vector3:
	return target.global_position + coffee.global_basis * Vector3(side, 0, 0.7)


func test_played_from_start_to_end() -> void:
	Career.level = 1
	Career.money = 0
	# At normal speed: he has to stand at the machine long enough to take the sip.
	await _start(1.0)
	pocket_pencil(_player, false)
	# The level is too small to stay out of sight, and getting caught is not what
	# this is about.
	_blind_everyone()
	var target := _round.assignment.targets[0].person
	check_equal(target.profile.role, Roles.EMPLOYEE, "the target is the employee")
	var coffee := CoffeePlan.all_machines(get_tree())[0]
	var fault: CoffeeFault = coffee.get_parent().get_node("CoffeeFault")
	var take: TakeSupply = get_tree().get_first_node_in_group("cleaning_carts").get_node("TakeDescaler")
	var plan := _round.plans[0]
	# The three steps, walked and pressed.
	check(await _use(take, take.global_position + take.global_basis * Vector3(0, 0, -0.8)), "descaler taken")
	check(Items.of(_player).has(CoffeeSabotage.DESCALER), "descaler in his pocket")
	check_equal(plan.done_count(), 1, "step 1")
	check(await _use(fault, _before(coffee, fault, 0.0)), "fault reported")
	# No handyman here: the machine opens itself.
	check(await until(func() -> bool: return coffee.is_flap_open, 20.0), "the flap opens by itself")
	check(await until(func() -> bool: return plan.done_count() == 2, 2.0), "descaler and flap")
	var fill: Sabotage = coffee.get_node("DescaleSabotage")
	check(await _use(fill, _before(coffee, fill, -0.2)), "refilled")
	check(await until(plan.is_complete, 2.0), "plan complete")
	check_equal(coffee.phase, Accident.Phase.ARMED, "armed")
	var exit: LiftExit = _level.get_node("LiftExit")
	check(await _walk_to(exit.global_position), "walked to the lift")
	check_equal(_player.pencil.prompt, "%s: %s" % [Texts.one(exit.label), Texts.one("BLOCKED_TARGETS", {"count": 1})],
			"the lift waits for the target")
	# Coffee is what he wants next.
	Routine.of(target).plan([&"coffee"])
	check(await until(func() -> bool: return target.health.is_dead, 150.0), "the target drinks and dies")
	check_equal(target.health.last_cause, &"coffee", "by the coffee")
	check(_round.is_won, "all targets gone")
	check(_round.earnings() > 0, "it pays: %d" % _round.earnings())
	check(await _use(exit, exit.global_position), "into the lift")
	check(await until(func() -> bool: return _level.get_node("Hud/EndScreen").visible, 5.0), "the end form")
	check(Career.money > 0, "paid out: %d" % Career.money)
