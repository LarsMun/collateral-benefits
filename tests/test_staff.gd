extends TestCase
## Staff: creation, routine, personalities and sitting down.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://world/furniture/workstation.tscn")

var _level: Node3D


func _load_floor(staff_seed: int) -> StaffSpawner:
	_level = FLOOR.instantiate()
	without_cutaway(_level)
	_level.set_script(null)
	stage.add_child(_level)
	pocket_pencil(_level.get_node("Player"))
	var spawner := StaffSpawner.new()
	spawner.staff = OFFICE_STAFF
	spawner.staff_seed = staff_seed
	spawner.autostart = false
	_level.add_child(spawner)
	return spawner


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func test_same_seed_gives_the_same_staff() -> void:
	var spawner := _load_floor(42)
	var heard := []
	var listener := func(profiles: Array[StaffProfile]) -> void: heard.append(profiles.size())
	PeopleEvents.staff_ready.connect(listener)
	var first := _describe(spawner.spawn())
	var again := _describe(spawner.spawn())
	spawner.staff_seed = 43
	var other := _describe(spawner.spawn())
	PeopleEvents.staff_ready.disconnect(listener)
	check_equal(again, first, "same seed")
	check(other != first, "other seed, other staff")
	check_equal(heard, [13, 13, 13], "staff_ready after every distribution")


## For one fixed seed the office staff is exactly this: a change in the
## spawner's randomness shows up here. Name, role, desk, personality.
const SEED_42: Array = [
	["Emre Oatway", "employee", "Desk10", "NONE"],
	["Noor Murgatroyd", "employee", "Desk4", "TALKER"],
	["Adaeze Staplehurst", "employee", "Desk6", "TALKER"],
	["Ferdinand Hazelhurst", "employee", "Desk3", "SMOKER"],
	["Beryl Bouzid", "employee", "Desk2", "COFFEE"],
	["Mei Quillfeather", "employee", "Desk9", "NONE"],
	["Maureen Dithers", "employee", "Desk7", "SMOKER"],
	["Roisin Cheung", "employee", "Desk1", "PANICKER"],
	["Stan Ledgerwood", "employee", "Desk5", "NONE"],
	["Gwendolyn Blenkinsop", "employee", "Desk8", "NONE"],
	["Priya Butterwick", "cleaner", "", "PANICKER"],
	["Poppy Fothergill", "guard", "", "TALKER"],
	["Siobhan Clipstone", "handyman", "", "SMOKER"],
]


func test_seed_42_gives_this_staff() -> void:
	TranslationServer.set_locale("en")
	var spawner := _load_floor(42)
	var staff: Array = spawner.spawn().map(func(profile: StaffProfile) -> Array:
		return [profile.display_name, profile.role.resource_path.get_file().get_basename(), String(profile.desk),
				StaffProfile.Personality.keys()[profile.personality]])
	check_equal(staff.size(), SEED_42.size(), "as many people")
	for i in mini(staff.size(), SEED_42.size()):
		check_equal(staff[i], SEED_42[i], "person %d" % i)


## Another language changes the names, not the people.
func test_same_people_in_every_language() -> void:
	var spawner := _load_floor(42)
	var english := _in_language(spawner, "en")
	var dutch := _in_language(spawner, "nl")
	TranslationServer.set_locale("en")
	check_equal(english.size(), dutch.size(), "same number of people")
	for i in english.size():
		check_equal(english[i], dutch[i], "person %d" % i)


## Per person the numbers of his name and job, his desk and his appearance.
func _in_language(spawner: StaffSpawner, language: String) -> Array:
	TranslationServer.set_locale(language)
	var titles := Texts.all(StaffNames.TITLES)
	return spawner.spawn().map(func(profile: StaffProfile) -> Array:
		var names := []
		for key: String in [StaffNames.FIRST_NAMES[profile.appearance.model], StaffNames.LAST_NAMES]:
			var options := Texts.all(key)
			names.append(options.find_custom(func(name: String) -> bool:
				return profile.display_name.begins_with(name + " ") or profile.display_name.ends_with(" " + name)))
		check(not names.has(-1), "name from the list: " + profile.display_name)
		return [names, titles.find(profile.title), profile.desk, profile.personality,
				profile.appearance.top_color, profile.appearance.head])


func _describe(profiles: Array[StaffProfile]) -> Array:
	return profiles.map(func(profile: StaffProfile) -> Array:
		return [profile.display_name, profile.title, profile.role.resource_path, profile.personality, profile.desk,
				profile.appearance.describe(), Routine.of(profile.person).rates])


func test_distribution_is_right_for_every_seed() -> void:
	var spawner := _load_floor(1)
	for staff_seed in range(1, 9):
		spawner.staff_seed = staff_seed
		var profiles := spawner.spawn()
		var names := {}
		var desks := {}
		var found := {}
		var jobs := {}
		for profile in profiles:
			names[profile.display_name] = true
			found[profile.personality] = true
			jobs[profile.role] = jobs.get(profile.role, 0) + 1
			if profile.desk != &"":
				desks[profile.desk] = true
			check(profile.person.profile == profile, "profile and person refer to each other")
			check(profile.person.is_in_group("staff"), "in group staff")
			check(profile.title != "", "everyone has a job")
		check_equal(names.size(), 13, "unique names")
		check_equal(desks.size(), 10, "own desks")
		check_equal(found.size(), StaffProfile.Personality.size(), "all personalities")
		check_equal(jobs, {Roles.EMPLOYEE: 10, Roles.CLEANER: 1,
				Roles.GUARD: 1, Roles.HANDYMAN: 1}, "jobs")


func test_every_role_gets_a_personality_but_a_guard_never_panics() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for role: StaffRole in [Roles.CLEANER, Roles.GUARD, Roles.HANDYMAN]:
		var found := {}
		for i in 200:
			found[StaffSpawner.personality_for(role, rng)] = true
		if role == Roles.GUARD:
			check(not found.has(StaffProfile.Personality.PANICKER), "a guard never panics")
			check_equal(found.size(), StaffProfile.Personality.size() - 1, "every other personality occurs")
		else:
			check_equal(found.size(), StaffProfile.Personality.size(), "every personality occurs")
	var spawner := _load_floor(1)
	var seen := {}
	for staff_seed in range(1, 21):
		spawner.staff_seed = staff_seed
		for profile in spawner.spawn():
			if profile.role != Roles.EMPLOYEE:
				seen[profile.personality] = true
	check(seen.size() > 1, "the spawner hands them out too: %s" % [seen.keys()])


func test_few_minutes_in_office() -> void:
	await _run_office(7)


func test_few_minutes_in_office_other_crew() -> void:
	await _run_office(11)


func _run_office(staff_seed: int) -> void:
	var spawner := _load_floor(staff_seed)
	var profiles := spawner.spawn()
	var done: Dictionary[Person, Array] = {}
	var moved_at: Dictionary[Person, float] = {}
	var last: Dictionary[Person, Vector3] = {}
	for profile in profiles:
		var person := profile.person
		done[person] = [Routine.of(person).activity]
		last[person] = person.global_position
		moved_at[person] = 0.0
		Routine.of(person).activity_changed.connect(func(id: StringName) -> void: done[person].append(id))
	var problems := {}
	for second in 240:
		await steps(60)
		var claimed := {}
		for person in done:
			var routine := Routine.of(person)
			if person.global_position.distance_to(last[person]) > 0.4:
				last[person] = person.global_position
				moved_at[person] = second
			if second - moved_at[person] > 45:
				problems["%s stands still at %s (%s)" % [person.name, person.global_position, routine.activity]] = true
			if absf(person.global_position.y) > 0.2:
				problems["%s is not on the floor" % person.name] = true
			if routine.activity == Routine.WORK and routine.state == Routine.State.BUSY:
				if not person.is_seated:
					problems["%s is not sitting at work" % person.name] = true
			# Whoever is busy somewhere must be the only one there.
			if routine.state == Routine.State.BUSY and routine.activity != Routine.CHAT:
				for spot: Spot in get_tree().get_nodes_in_group("spots"):
					if spot.global_position.distance_to(person.global_position) < 0.4:
						if claimed.has(spot) or spot.occupant != person:
							problems["%s taken twice" % spot.name] = true
						claimed[spot] = true
	for problem: String in problems:
		check(false, problem)
	var coffee := {}
	for person in done:
		var kinds := {}
		for id: StringName in done[person]:
			kinds[id] = true
		# Whoever works several times per break, with a favourite, sees less in four minutes.
		var least := 3 if person.profile.role.work_before_break == 1 else 2
		check(kinds.size() >= least, "%s (%s, %s) only does %s" % [person.name, person.profile.title, person.profile.personality, kinds.keys()])
		coffee[person] = done[person].count(&"coffee")
	var total := 0.0
	for person: Person in coffee:
		total += coffee[person]
	for person: Person in coffee:
		# His own daily routine (the handyman) has its own breaks.
		if person.profile.personality == StaffProfile.Personality.COFFEE and person.profile.role.routine == null:
			check(coffee[person] > total / coffee.size() * 1.5, "%s (%s) coffee: %d, average %.1f" % [person.name, person.profile.title, coffee[person], total / coffee.size()])


func test_take_over_and_hand_back() -> void:
	var spawner := _load_floor(5)
	var profiles := spawner.spawn()
	var person: Person = profiles[0].person
	var routine := Routine.of(person)
	var walking := await until(func() -> bool:
		return routine.state == Routine.State.WALKING and person.is_walking, 60.0)
	check(walking, "he sets off")
	var accident := RefCounted.new()
	check(person.take_control(accident, 10), "accident takes over")
	check(not person.is_walking, "routine stops at once")
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		check(spot.occupant != person, "%s is released" % spot.name)
	await steps(5)
	person.walk_to(person.global_position + Vector3(0, 0, 0.8))
	await steps(180)
	check(not person.is_walking and person.controller == accident, "routine stays off")
	person.release_control(accident)
	await steps(120)
	check(person.controller == routine and routine.activity != &"", "then he carries on")


func test_skittish_flees_from_accident() -> void:
	var spawner := _load_floor(3)
	var panicker: Person
	var calm: Person
	for profile in spawner.spawn():
		if profile.personality == StaffProfile.Personality.PANICKER:
			panicker = profile.person
		elif profile.personality == StaffProfile.Personality.NONE and profile.role == Roles.EMPLOYEE:
			calm = profile.person
	await until(func() -> bool: return Routine.of(panicker)._has_paths(), 10.0)
	var before := panicker.global_position
	var accident := Accident.new()
	stage.add_child(accident)
	accident.global_position = before + Vector3(1, 0, 0)
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	check_equal(Routine.of(panicker).activity, Routine.FLEE, "is startled")
	check(Routine.of(calm).activity != Routine.FLEE, "an ordinary colleague is not")
	var away := await until(func() -> bool: return panicker.global_position.distance_to(before) > 4.0, 10.0)
	check(away, "runs away")
	var back := await until(func() -> bool: return Routine.of(panicker).activity != Routine.FLEE, 30.0)
	check(back, "and calms down again")
	check(panicker.walk_speed < 2.4, "walks normally again")


func test_chatter_and_colleague_face_each_other() -> void:
	var spawner := _load_floor(9)
	var talker: Routine
	for profile in spawner.spawn():
		if profile.personality == StaffProfile.Personality.TALKER:
			talker = Routine.of(profile.person)
	talker.needs[Routine.CHAT] = 1000.0
	var chatting := await until(func() -> bool:
		return talker.state == Routine.State.CHATTING and talker._chat_left < 5.0, 60.0)
	check(chatting, "he finds someone")
	if not chatting:
		return
	var one := talker._person
	var two := talker._partner._person
	for pair: Array in [[one, two], [two, one]]:
		var offset: Vector3 = pair[1].global_position - pair[0].global_position
		offset.y = 0.0
		check((-pair[0].global_basis.z).dot(offset.normalized()) > 0.9, "%s faces the other" % pair[0].name)
		check(offset.length() > 0.5 and offset.length() < 2.6, "distance %.2f" % offset.length())
		check(not pair[0].is_seated, "stands")
	var partner := talker._partner
	check(await until(func() -> bool: return partner.state == Routine.State.BUSY, 15.0), "colleague carries on")


func test_smooth_sitting_and_standing_up() -> void:
	add_floor()
	var workstation: Workstation = WORKSTATION.instantiate()
	stage.add_child(workstation)
	var person := _add_person(Vector3(3, 0, 3))
	await steps(5)
	var heard := []
	person.sat_down.connect(func() -> void: heard.append("sat"))
	person.stood_up.connect(func() -> void: heard.append("stood"))
	person.arrived.connect(func() -> void: heard.append("arrived"))
	var seat := workstation.occupy()
	person.sit_down(seat, CharacterLook.Action.TYPE)
	var last := person.global_position
	var jump := 0.0
	for i in 400:
		await steps(1)
		jump = maxf(jump, last.distance_to(person.global_position))
		last = person.global_position
	check_equal(heard, ["sat"], "only sat_down")
	check(person.is_seated and person.global_position.distance_to(seat.origin) < 0.01, "sits on the chair")
	check(jump < 0.1, "does not jump: %.2f m in one step" % jump)

	person.walk_to(Vector3(-3, 0, 3))
	await steps(30)
	check_equal(heard, ["sat", "stood"], "first stand up")
	check(person.global_position.x < -0.3, "stands on the side he has to go to")
	check(await until(func() -> bool: return heard.has("arrived"), 10.0), "then walks on")

	person.sit_at(seat)
	check(person.is_seated and person.global_position.is_equal_approx(seat.origin), "sit_at places directly")
	person.act(CharacterLook.Action.TALK)
	await steps(40)
	check(not person.is_seated, "he talks standing up")


func test_unusable_workstation_is_skipped() -> void:
	var spawner := _load_floor(21)
	var workers: Array[Person] = []
	for profile in spawner.spawn():
		if profile.role == Roles.EMPLOYEE and profile.personality == StaffProfile.Personality.NONE:
			workers.append(profile.person)
	# One loses his chair, the other finds a dead person in his spot.
	var workstation := Routine.of(workers[0])._stop.seat
	workstation.get_node("Chair").add_to_group("broken")
	var away := await until(func() -> bool: return not workers[1].is_seated, 60.0)
	check(away, "leaves his spot")
	var body := _add_person(Vector3.ZERO)
	body.global_position = Routine.of(workers[1])._workstation_at(_desk_of(workers[1])).occupy().origin
	body.health.take_damage(INF, &"test")
	await until(func() -> bool: return not workers[0].is_seated, 60.0)
	var done := {workers[0]: {}, workers[1]: {}}
	for second in 120:
		await steps(60)
		for person: Person in done:
			var routine := Routine.of(person)
			# At meetings and lunch he may sit.
			var at_desk := _flat_distance(person, _desk_of(person)) < 1.0
			check(not (person.is_seated and at_desk), "%s sits anyway" % person.name)
			if routine.state == Routine.State.BUSY:
				done[person][routine.activity] = true
	for person: Person in done:
		check(done[person].size() >= 2 and not done[person].has(Routine.WORK),
				"%s deed %s" % [person.name, done[person].keys()])


func _flat_distance(one: Node3D, other: Node3D) -> float:
	return Vector2(one.global_position.x - other.global_position.x, one.global_position.z - other.global_position.z).length()


func _desk_of(person: Person) -> Spot:
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.name == person.profile.desk:
			return spot
	return null


func test_guard_continues_after_alarm() -> void:
	var spawner := _load_floor(4)
	var guard: Person
	for profile in spawner.spawn():
		if profile.role == Roles.GUARD:
			guard = profile.person
	var duty := RefCounted.new()
	check(guard.take_control(duty, 10), "alarm takes over the guard")
	guard.walk_speed = 3.0
	guard.walk_to(Vector3(4, 0, 4.8))
	await steps(400)
	PeopleEvents.alarm_cleared.emit()
	guard.release_control(duty)
	var seen := {}
	var back := await until(func() -> bool:
		if Routine.of(guard).state == Routine.State.BUSY:
			seen[Routine.of(guard).activity] = true
		return seen.has(Routine.GUARD_POST) and seen.has(Routine.PATROL), 120.0)
	check(back, "back at post and on patrol, did %s" % [seen.keys()])
	check(guard.walk_speed < 2.0, "walks normally again")


## How many of each role there are is in the level, not in the spawner.
func test_the_level_says_how_many_of_each_role() -> void:
	var empty := StaffSpawner.new()
	empty.autostart = false
	stage.add_child(empty)
	check(empty.spawn().is_empty(), "without a staff list from the level nobody comes")
	empty.free()
	var spawner := _load_floor(11)
	var list := StaffLists.plus(StaffLists.only(OFFICE_STAFF, [Roles.CLEANER], false), StaffLists.group_of(Roles.GUARD, 2))
	spawner.staff = list
	var counts: Dictionary[StaffRole, int] = {}
	for profile in spawner.spawn():
		counts[profile.role] = counts.get(profile.role, 0) + 1
	check_equal(counts.get(Roles.CLEANER, 0), 0, "no cleaner when the level has none")
	check_equal(counts.get(Roles.GUARD, 0), 3, "a guard more for every one the level adds")
	check_equal(counts.get(Roles.EMPLOYEE, 0), 10, "employees as the level says")
	check_equal(counts.get(Roles.HANDYMAN, 0), 1, "one handyman")


## Lunch is not coffee: at a lunch spot without a chair nobody holds a cup.
func test_lunch_shows_no_cup() -> void:
	var level: Node3D = preload("res://levels/test_level/test_level.tscn").instantiate()
	without_cutaway(level)
	(level.get_node("Staff") as StaffSpawner).time_scale = 4.0
	stage.add_child(level)
	var spot := Spot.of_kind(get_tree(), Spot.Kind.LUNCH)[0]
	check(spot.get_node_or_null("Seat") == null, "the test level's lunch spot has no chair")
	var has_lunch := func(person: Node) -> bool:
		var routine := Routine.of(person as Person)
		return routine != null and routine.needs.has(&"lunch")
	check(await until(func() -> bool: return get_tree().get_nodes_in_group("staff").any(has_lunch), 10.0),
			"someone goes to lunch")
	var lunchers := get_tree().get_nodes_in_group("staff").filter(has_lunch)
	var luncher: Person = null if lunchers.is_empty() else lunchers[0]
	if luncher == null:
		return
	var routine := Routine.of(luncher)
	routine.needs[&"lunch"] = 1000.0
	var at_lunch := await until(func() -> bool:
		return routine.state == Routine.State.BUSY and routine.activity == &"lunch", 90.0)
	check(at_lunch, "arrives at lunch")
	var drank := false
	var cup := false
	for i in 30:
		await steps(4)
		if routine.activity != &"lunch":
			break
		drank = drank or luncher.look.action == CharacterLook.Action.DRINK
		cup = cup or luncher.look._mug.visible
	check(not drank, "does not drink at lunch")
	check(not cup, "no cup in hand at lunch")
