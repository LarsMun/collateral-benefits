extends TestCase
## Staff take a coffee machine fault into account: nobody fetches coffee there
## while it is open, whoever is on the way chooses something else, a working
## machine elsewhere takes over, and after the fault coffee is normal again.
## Each case in the office and in the test level.

const LEVELS: Array[String] = [
	"res://office/play_office.tscn",
	"res://levels/test_level/test_level.tscn",
]

var _level: Node3D
var _fault: CoffeeFault
var _machine_spot: Spot
var _person: Person
var _routine: Routine


func _start(path: String, with_handyman: bool = false) -> void:
	for child in stage.get_children():
		child.free()
	_level = (load(path) as PackedScene).instantiate()
	without_cutaway(_level)
	var spawner := _level.get_node("Staff") as StaffSpawner
	spawner.staff_seed = 5
	spawner.time_scale = 4.0
	(_level.get_node("Assignment") as Assignment).random_seed = 3
	stage.add_child(_level)
	await until(func() -> bool: return not CoffeePlan.all_machines(get_tree()).is_empty() \
			and CoffeePlan.all_machines(get_tree())[0].spot != null \
			and CoffeePlan.all_machines(get_tree())[0].get_parent().has_node("CoffeeFault"), 10.0)
	await steps(10)
	for watcher in get_tree().get_nodes_in_group("watchers"):
		watcher.process_mode = Node.PROCESS_MODE_DISABLED
	var coffee := CoffeePlan.all_machines(get_tree())[0]
	_machine_spot = coffee.spot
	_fault = coffee.get_parent().get_node("CoffeeFault")
	# The fault stays open until the test closes it: no handyman, no self-service.
	_fault.set_physics_process(with_handyman)
	_person = null
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var routine := Routine.of(person)
		if _person == null and person.profile.role == Roles.EMPLOYEE:
			_person = person
			_routine = routine
		elif routine != null and not (with_handyman and person.profile.role.repairs_faults):
			routine.process_mode = Node.PROCESS_MODE_DISABLED # the others keep still
	check(_person != null, "an employee in " + path)


## Coffee is now what he wants most, and he chooses at once.
func _want_coffee() -> void:
	for id in _routine.needs:
		_routine.needs[id] = 0.0
	_routine.rates[&"coffee"] = 1.0
	_routine.needs[&"coffee"] = 1000.0
	_routine._base_done = 99
	_routine._queue.clear()
	if _routine.state != Routine.State.WALKING:
		_routine.state = Routine.State.IDLE
		_routine._left = 0.0


func _heads_for(spot: Spot) -> bool:
	return _routine.activity == &"coffee" and _routine._stop != null and _routine._stop.spot == spot


func _open_fault() -> void:
	check(_fault.perform(null), "the fault is reported")


## A second, working coffee place, further from him than the first machine,
## so that without the fault he would choose the first.
func _second_machine() -> Spot:
	var spot := Spot.new()
	spot.kind = Spot.Kind.COFFEE
	_level.add_child(spot)
	var toward := _machine_spot.global_position - _person.global_position
	toward.y = 0.0
	var best := _person.global_position
	for i in 16:
		var direction := toward.normalized().rotated(Vector3.UP, PI + i * TAU / 16.0)
		var point := _person.nearest_walkable(_person.global_position + direction * (toward.length() + 2.0))
		if _routine._can_reach(point) and point.distance_to(_person.global_position) > best.distance_to(_person.global_position):
			best = point
	spot.global_position = best
	check(best.distance_to(_person.global_position) > toward.length(), "second machine further away")
	return spot


## Waits while he might still come to the broken machine; true if he used it.
func _used_broken_machine(seconds: float) -> bool:
	var used := [false]
	await until(func() -> bool:
		used[0] = used[0] or Person.using(_machine_spot) == _person
		return used[0], seconds)
	return used[0]


func test_nobody_fetches_coffee_while_the_fault_is_open() -> void:
	for path in LEVELS:
		await _start(path)
		_open_fault()
		_want_coffee()
		var went := [false]
		await until(func() -> bool:
			went[0] = went[0] or _heads_for(_machine_spot) or Person.using(_machine_spot) == _person
			return went[0], 12.0)
		check(not went[0], "nobody heads for the broken machine in " + path)
		check(_routine.activity != &"" and _routine.activity != &"coffee",
				"he does something else in %s: %s" % [path, _routine.activity])


func test_whoever_is_on_the_way_chooses_something_else() -> void:
	for path in LEVELS:
		await _start(path)
		_want_coffee()
		check(await until(func() -> bool:
			return _heads_for(_machine_spot) and _routine.state == Routine.State.WALKING, 10.0),
				"on the way to the coffee in " + path)
		_open_fault()
		var used := [false]
		check(await until(func() -> bool:
			used[0] = used[0] or Person.using(_machine_spot) == _person
			return not _heads_for(_machine_spot), 5.0), "he turns away in " + path)
		check(not used[0], "before he got there in " + path)
		check(_machine_spot.occupant != _person, "he lets go of the machine in " + path)
		check(not await _used_broken_machine(8.0), "and never drinks there in " + path)


func test_another_working_machine_takes_over() -> void:
	for path in LEVELS:
		await _start(path)
		var other := _second_machine()
		_want_coffee()
		check(await until(func() -> bool:
			return _heads_for(_machine_spot) and _routine.state == Routine.State.WALKING, 10.0),
				"first on the way to the nearest machine in " + path)
		_open_fault()
		check(await until(func() -> bool: return Person.using(other) == _person, 20.0),
				"he drinks coffee at the working machine in " + path)
		check(Person.using(_machine_spot) != _person, "not at the broken one in " + path)


func test_after_the_fault_coffee_as_usual() -> void:
	for path in LEVELS:
		await _start(path)
		_open_fault()
		_fault.close()
		_want_coffee()
		check(await until(func() -> bool: return Person.using(_machine_spot) == _person, 30.0),
				"he fetches coffee at the machine again in " + path)


func test_handyman_dies_after_opening_the_flap() -> void:
	await _start(LEVELS[0], true)
	var handyman: Person = null
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile.role.repairs_faults:
			handyman = person
	check(handyman != null, "a handyman in the office")
	_open_fault()
	var coffee := CoffeePlan.all_machines(get_tree())[0]
	check(await until(func() -> bool: return coffee.is_flap_open, 120.0), "the handyman opens the flap")
	check(_fault.is_in_group(FaultReport.GROUP), "the fault is still open while he works")
	check(not _shows_self_service(coffee), "no self-service text when the handyman opens the flap")
	handyman.health.take_damage(INF, &"test")
	check(await until(func() -> bool: return not _machine_spot.out_of_order, 2.0),
			"the machine is no longer out of order")
	_want_coffee()
	check(await until(func() -> bool: return Person.using(_machine_spot) == _person, 60.0),
			"staff fetch coffee there again")


## The machine says itself that it opened its flap, when no handyman comes.
func test_machine_says_it_opened_itself() -> void:
	await _start(LEVELS[1], true)
	for person: Person in get_tree().get_nodes_in_group("staff"):
		check(not person.profile.role.repairs_faults, "no handyman in the test level")
	var coffee := CoffeePlan.all_machines(get_tree())[0]
	check(not _shows_self_service(coffee), "no self-service text before the fault")
	_open_fault()
	check(await until(func() -> bool: return coffee.is_flap_open, CoffeeFault.SELF_SERVICE_TIME + 3.0),
			"the machine opens its flap itself")
	check(_shows_self_service(coffee), "the machine shows the self-service text")


func _shows_self_service(coffee: CoffeeAccident) -> bool:
	var text := coffee._popup.current_text()
	return text != "" and (text == Texts.one("COFFEE_SELF_OPENED_1") or text == Texts.one("COFFEE_SELF_OPENED_2"))
