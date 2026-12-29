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


func test_played_from_start_to_end() -> void:
	Career.level = 1
	Career.money = 0
	# At normal speed: he has to stand at the machine long enough to take the sip.
	await _start(1.0)
	_blind_everyone()
	var target := _round.assignment.targets[0].person
	check_equal(target.profile.role, Roles.EMPLOYEE, "the target is the employee")
	var coffee := CoffeePlan.all_machines(get_tree())[0]
	var plan := _round.plans[0]
	# The three steps, as the coffee plan tests take them.
	Items.of(_player).add(CoffeeSabotage.DESCALER)
	coffee.open_flap()
	check(await until(func() -> bool: return plan.done_count() == 2, 2.0), "descaler and flap")
	check((coffee.get_node("DescaleSabotage") as Sabotage).perform(_player), "refilled")
	check(await until(plan.is_complete, 2.0), "plan complete")
	check_equal(coffee.phase, Accident.Phase.ARMED, "armed")
	# Coffee is what he wants next.
	Routine.of(target).plan([&"coffee"])
	check(await until(func() -> bool: return target.health.is_dead, 150.0), "the target drinks and dies")
	check_equal(target.health.last_cause, &"coffee", "by the coffee")
	check(_round.is_won, "all targets gone")
	check(_round.earnings() > 0, "it pays: %d" % _round.earnings())
	var exit: LiftExit = _level.get_node("LiftExit")
	check(exit.perform(_player), "into the lift")
	check(await until(func() -> bool: return _level.get_node("Hud/EndScreen").visible, 5.0), "the end form")
	check(Career.money > 0, "paid out: %d" % Career.money)
