extends TestCase
## The test level: two rooms, four people, two workstations, a coffee machine and
## a lift, put together from scenes and data only. Played from start to end.

const LEVEL := preload("res://levels/test_level/test_level.tscn")
const FOLDER := "res://levels/test_level/"

var _level: Node3D
var _round: OfficeRound
var _player: Consultant
var _unwatched_since: int = -1


func _start(time_scale: float = 4.0, staff_seed: int = 7) -> void:
	for child in stage.get_children():
		child.free()
	_level = LEVEL.instantiate()
	without_cutaway(_level)
	var spawner := _level.get_node("Staff") as StaffSpawner
	spawner.staff_seed = staff_seed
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


func test_has_no_code_of_its_own() -> void:
	var files := DirAccess.get_files_at(FOLDER)
	check(files.size() >= 2, "the level and its staff list are there")
	for file in files:
		check(file.get_extension() in ["tscn", "tres"], "only scenes and data: " + file)


func test_four_people_who_keep_busy() -> void:
	await _start()
	var staff := _staff()
	check_equal(staff.size(), 4, "four people")
	var roles: Array[StaffRole] = []
	for person in staff:
		roles.append(person.profile.role)
	check_equal(roles.count(Roles.EMPLOYEE), 2, "two employees")
	check(Roles.GUARD in roles and Roles.CLEANER in roles, "a guard and a cleaner")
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


## Unseen stretches of at least `UNSEEN_SECONDS` at the machine, measured with the
## witnesses' own check, over `SIGHT_MINUTES` per staff seed.
const SIGHT_SEEDS: Array[int] = [7, 11, 23, 42]
const SIGHT_MINUTES := 3.0
const UNSEEN_SECONDS := 5.0
const SIGHT_WARM_UP := 20.0
## How long nobody has looked before he starts refilling in the play-through.
const UNWATCHED_BEFORE := 0.5
## Walking distance from which nobody reaches him before he is done.
const CLEAR_DISTANCE := 4.5


func test_the_coffee_machine_is_sometimes_unwatched() -> void:
	var chances := 0
	var minutes := 0.0
	var per_seed: Array[String] = []
	for staff_seed in SIGHT_SEEDS:
		await _start(1.0, staff_seed)
		var coffee := CoffeePlan.all_machines(get_tree())[0]
		var fill: Sabotage = coffee.get_node("DescaleSabotage")
		# The player waits where he stands to refill it.
		_player.global_position = _before(coffee, fill, -0.2)
		var seen := _is_watched.bind(_player)
		# He needs this long to fetch the descaler and report the fault first.
		await steps(int(SIGHT_WARM_UP * Engine.physics_ticks_per_second))
		var found: int = await _unseen_chances(seen, SIGHT_MINUTES * 60.0)
		per_seed.append("seed %d: %d" % [staff_seed, found])
		chances += found
		minutes += SIGHT_MINUTES
	print("Unwatched coffee machine: ", ", ".join(per_seed))
	check(chances >= minutes, "at least one unseen moment a minute: %s" % [per_seed])


## Does any witness see the player as he would see him sabotage?
func _is_watched(body: Node3D) -> bool:
	return get_tree().get_nodes_in_group("watchers").any(func(watcher: Watcher) -> bool:
		return watcher._sees_sabotage(body))


func _walking_distance(from: Vector3, to: Vector3) -> float:
	var map := _player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, from),
			NavigationServer3D.map_get_closest_point(map, to), true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## True once nobody has seen the player for `seconds`, and nobody is close
## enough to walk up while he is busy.
func _unwatched(seconds: float) -> bool:
	var now := Engine.get_physics_frames()
	var near := _staff().any(func(person: Person) -> bool:
		return _walking_distance(person.global_position, _player.global_position) < CLEAR_DISTANCE)
	if near or _is_watched(_player):
		_unwatched_since = -1
		return false
	if _unwatched_since < 0:
		_unwatched_since = now
	return now - _unwatched_since >= int(seconds * Engine.physics_ticks_per_second)


## Plays on for `seconds` and counts the chances: every stretch of at least
## UNSEEN_SECONDS in which `seen` is false, one more for every further minute it lasts.
func _unseen_chances(seen: Callable, seconds: float) -> int:
	var tick := 1.0 / Engine.physics_ticks_per_second
	var unseen := 0.0
	var chances := 0
	for frame in int(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if seen.call():
			chances += _chances_in(unseen)
			unseen = 0.0
		else:
			unseen += tick
	return chances + _chances_in(unseen)


func _chances_in(unseen: float) -> int:
	return 0 if unseen < UNSEEN_SECONDS else ceili(unseen / 60.0)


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
	# He waits at the machine until nobody is looking, as a player would.
	check(await _walk_to(_before(coffee, fill, -0.2)), "at the machine")
	check(await until(_unwatched.bind(UNWATCHED_BEFORE), 120.0), "a moment nobody looks")
	check(await _use(fill, _before(coffee, fill, -0.2)), "refilled")
	check(not _round.is_over and not _player.health.is_dead, "not caught refilling")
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
