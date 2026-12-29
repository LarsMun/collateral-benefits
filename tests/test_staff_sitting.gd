extends TestCase
## Sitting at meetings and lunch, and for minutes on end without anyone getting stuck.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const FLOOR := preload("res://office/office_floor.tscn")
const MINUTES := 5
const SEATED_ACTIVITIES: Array[StringName] = [&"lunch", &"meeting"]


func _load_floor(staff_seed: int) -> StaffSpawner:
	var level: Node3D = FLOOR.instantiate()
	without_cutaway(level)
	level.set_script(null)
	stage.add_child(level)
	pocket_pencil(level.get_node("Player"))
	var spawner := StaffSpawner.new()
	spawner.staff = OFFICE_STAFF
	spawner.staff_seed = staff_seed
	spawner.autostart = false
	level.add_child(spawner)
	return spawner


func test_long_in_office_seed_21() -> void:
	await _run_office(21)


func test_long_in_office_seed_22() -> void:
	await _run_office(22)


func test_long_in_office_seed_23() -> void:
	await _run_office(23)


## Everyone who lunches or meets sits, gets loose again and keeps moving.
func _run_office(staff_seed: int) -> void:
	var spawner := _load_floor(staff_seed)
	var treat := TreatBreak.new()
	treat.random_seed = staff_seed
	spawner.get_parent().add_child(treat)
	var rounds := {"count": 0}
	treat.gathered.connect(func(_guests: Array[Person]) -> void: rounds.count += 1)
	var profiles := spawner.spawn()
	var moved_at: Dictionary[Person, int] = {}
	var last: Dictionary[Person, Vector3] = {}
	var sat: Dictionary[StringName, int] = {}
	var problems := {}
	for profile in profiles:
		var person := profile.person
		moved_at[person] = 0
		last[person] = person.global_position
		person.sat_down.connect(func() -> void:
			var id := Routine.of(person).activity
			sat[id] = sat.get(id, 0) + 1)
		person.stood_up.connect(func() -> void:
			if person.nearest_walkable(person.global_position).distance_to(person.global_position) > 0.3:
				problems["%s stands up inside furniture" % person.name] = true)
	for second in MINUTES * 60:
		await steps(60)
		for person in moved_at:
			var routine := Routine.of(person)
			if person.global_position.distance_to(last[person]) > 0.4:
				last[person] = person.global_position
				moved_at[person] = second
			elif second - moved_at[person] > 45:
				problems["%s stands still at %s (%s)" % [person.name, person.global_position, routine.activity]] = true
			if routine.state == Routine.State.BUSY and routine.activity in SEATED_ACTIVITIES:
				if not person.is_seated and not person.is_changing_seat():
					problems["%s stands at %s" % [person.name, routine.activity]] = true
	for problem: String in problems:
		check(false, problem)
	check(rounds.count >= 1, "the treat comes in between")
	for id in SEATED_ACTIVITIES:
		check(sat.get(id, 0) >= 3, "%s: sat down %d times" % [id, sat.get(id, 0)])


func test_startled_out_of_the_chair_he_gets_loose() -> void:
	var spawner := _load_floor(7)
	var person: Person = spawner.spawn()[0].person
	await until(func() -> bool: return Routine.of(person)._has_paths(), 10.0)
	for kind: Spot.Kind in [Spot.Kind.LUNCH, Spot.Kind.MEETING]:
		for spot in Spot.of_kind(get_tree(), kind):
			var fright := RefCounted.new()
			person.take_control(fright, 30)
			person.sit_at(spot.get_node("Seat").global_transform)
			await steps(5)
			person.is_seated = false # this is how Watcher does it
			person.act(CharacterLook.Action.STARTLE)
			var goal := Spot.of_kind(get_tree(), Spot.Kind.GUARD)[0].global_position
			person.walk_to(goal)
			var start := spot.global_position
			check(await until(func() -> bool: return person.global_position.distance_to(start) > 2.5, 6.0),
					"gets stuck at %s" % spot.name)
			person.release_control(fright)


func test_nobody_sits_on_a_dead_person() -> void:
	var spawner := _load_floor(7)
	var profiles := spawner.spawn()
	var body: Person = profiles[0].person
	var spot := Spot.of_kind(get_tree(), Spot.Kind.LUNCH)[0]
	body.take_control(self, 30)
	body.sit_at(spot.get_node("Seat").global_transform)
	body.health.take_damage(INF, &"test")
	check(not Routine.of(profiles[1].person)._is_chair_free(spot), "that chair is taken")
	check(Routine.of(profiles[1].person)._is_chair_free(Spot.of_kind(get_tree(), Spot.Kind.LUNCH)[1]), "the other is not")
