extends TestCase
## Personeel: aanmaken, dagritme, persoonlijkheden en gaan zitten.

const FLOOR := preload("res://office/office_floor.tscn")
const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://office/furniture/workstation.tscn")

var _level: Node3D


func _load_floor(staff_seed: int) -> StaffSpawner:
	_level = FLOOR.instantiate()
	without_cutaway(_level)
	_level.set_script(null)
	stage.add_child(_level)
	pocket_pencil(_level.get_node("Player"))
	var spawner := StaffSpawner.new()
	spawner.staff_seed = staff_seed
	spawner.autostart = false
	_level.add_child(spawner)
	return spawner


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func test_zelfde_seed_geeft_hetzelfde_personeel() -> void:
	var spawner := _load_floor(42)
	var heard := []
	var listener := func(profiles: Array[StaffProfile]) -> void: heard.append(profiles.size())
	Events.staff_ready.connect(listener)
	var first := _describe(spawner.spawn())
	var again := _describe(spawner.spawn())
	spawner.staff_seed = 43
	var other := _describe(spawner.spawn())
	Events.staff_ready.disconnect(listener)
	check_equal(again, first, "zelfde seed")
	check(other != first, "andere seed, ander personeel")
	check_equal(heard, [13, 13, 13], "staff_ready na elke verdeling")


## Een andere taal verandert de namen, niet de mensen.
func test_zelfde_mensen_in_elke_taal() -> void:
	var spawner := _load_floor(42)
	var english := _in_language(spawner, "en")
	var dutch := _in_language(spawner, "nl")
	TranslationServer.set_locale("en")
	check_equal(english.size(), dutch.size(), "evenveel mensen")
	for i in english.size():
		check_equal(english[i], dutch[i], "persoon %d" % i)


## Per persoon de nummers van zijn naam en functie, zijn bureau en zijn uiterlijk.
func _in_language(spawner: StaffSpawner, language: String) -> Array:
	TranslationServer.set_locale(language)
	var titles := Texts.all(StaffNames.TITLES)
	return spawner.spawn().map(func(profile: StaffProfile) -> Array:
		var names := []
		for key: String in [StaffNames.FIRST_NAMES[profile.appearance.model], StaffNames.LAST_NAMES]:
			var options := Texts.all(key)
			names.append(options.find_custom(func(name: String) -> bool:
				return profile.display_name.begins_with(name + " ") or profile.display_name.ends_with(" " + name)))
		check(not names.has(-1), "naam uit de lijst: " + profile.display_name)
		return [names, titles.find(profile.title), profile.desk, profile.personality,
				profile.appearance.top_color, profile.appearance.head])


func _describe(profiles: Array[StaffProfile]) -> Array:
	return profiles.map(func(profile: StaffProfile) -> Array:
		return [profile.display_name, profile.title, profile.job, profile.personality, profile.desk,
				profile.appearance.describe(), Routine.of(profile.person).rates])


func test_verdeling_klopt_bij_elke_seed() -> void:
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
			jobs[profile.job] = jobs.get(profile.job, 0) + 1
			if profile.desk != &"":
				desks[profile.desk] = true
			check(profile.person.profile == profile, "profiel en persoon verwijzen naar elkaar")
			check(profile.person.is_in_group("staff"), "in groep staff")
			check(profile.title != "", "iedereen heeft een functie")
		check_equal(names.size(), 13, "unieke namen")
		check_equal(desks.size(), 10, "eigen bureaus")
		check_equal(found.size(), StaffProfile.Personality.size(), "alle persoonlijkheden")
		check_equal(jobs, {StaffProfile.Job.EMPLOYEE: 10, StaffProfile.Job.CLEANER: 1,
				StaffProfile.Job.GUARD: 1, StaffProfile.Job.HANDYMAN: 1}, "banen")


func test_paar_minuten_op_kantoor() -> void:
	await _run_office(7)


func test_paar_minuten_op_kantoor_andere_ploeg() -> void:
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
				problems["%s staat stil bij %s (%s)" % [person.name, person.global_position, routine.activity]] = true
			if absf(person.global_position.y) > 0.2:
				problems["%s is niet op de vloer" % person.name] = true
			if routine.activity == Routine.WORK and routine.state == Routine.State.BUSY:
				if not person.is_seated:
					problems["%s zit niet aan het werk" % person.name] = true
			# Wie ergens bezig is, moet daar de enige zijn.
			if routine.state == Routine.State.BUSY and routine.activity != Routine.CHAT:
				for spot: Spot in get_tree().get_nodes_in_group("spots"):
					if spot.global_position.distance_to(person.global_position) < 0.4:
						if claimed.has(spot) or spot.occupant != person:
							problems["%s dubbel bezet" % spot.name] = true
						claimed[spot] = true
	for problem: String in problems:
		check(false, problem)
	var coffee := {}
	for person in done:
		var kinds := {}
		for id: StringName in done[person]:
			kinds[id] = true
		check(kinds.size() >= 3, "%s doet alleen %s" % [person.name, kinds.keys()])
		coffee[person] = done[person].count(&"coffee")
	var total := 0.0
	for person: Person in coffee:
		total += coffee[person]
	for person: Person in coffee:
		if person.profile.personality == StaffProfile.Personality.COFFEE:
			check(coffee[person] > total / coffee.size() * 1.5, "koffie: %d, gemiddeld %.1f" % [coffee[person], total / coffee.size()])


func test_overnemen_en_teruggeven() -> void:
	var spawner := _load_floor(5)
	var profiles := spawner.spawn()
	var person: Person = profiles[0].person
	var routine := Routine.of(person)
	var walking := await until(func() -> bool:
		return routine.state == Routine.State.WALKING and person.is_walking, 60.0)
	check(walking, "hij gaat op stap")
	var accident := RefCounted.new()
	check(person.take_control(accident, 10), "ongeval neemt over")
	check(not person.is_walking, "dagritme stopt direct")
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		check(spot.occupant != person, "%s is vrijgegeven" % spot.name)
	await steps(5)
	person.walk_to(person.global_position + Vector3(0, 0, 0.8))
	await steps(180)
	check(not person.is_walking and person.controller == accident, "dagritme blijft eraf")
	person.release_control(accident)
	await steps(120)
	check(person.controller == routine and routine.activity != &"", "daarna gaat hij verder")


func test_schichtige_vlucht_voor_ongeval() -> void:
	var spawner := _load_floor(3)
	var panicker: Person
	var calm: Person
	for profile in spawner.spawn():
		if profile.personality == StaffProfile.Personality.PANICKER:
			panicker = profile.person
		elif profile.personality == StaffProfile.Personality.NONE and profile.job == StaffProfile.Job.EMPLOYEE:
			calm = profile.person
	await until(func() -> bool: return Routine.of(panicker)._has_paths(), 10.0)
	var before := panicker.global_position
	var accident := Accident.new()
	stage.add_child(accident)
	accident.global_position = before + Vector3(1, 0, 0)
	Events.accident_struck.emit(accident, [] as Array[Node3D])
	check_equal(Routine.of(panicker).activity, Routine.FLEE, "schrikt")
	check(Routine.of(calm).activity != Routine.FLEE, "een gewone collega niet")
	var away := await until(func() -> bool: return panicker.global_position.distance_to(before) > 4.0, 10.0)
	check(away, "rent weg")
	var back := await until(func() -> bool: return Routine.of(panicker).activity != Routine.FLEE, 30.0)
	check(back, "en komt weer tot rust")
	check(panicker.walk_speed < 2.4, "loopt weer gewoon")


func test_prater_en_collega_kijken_elkaar_aan() -> void:
	var spawner := _load_floor(9)
	var talker: Routine
	for profile in spawner.spawn():
		if profile.personality == StaffProfile.Personality.TALKER:
			talker = Routine.of(profile.person)
	talker.needs[Routine.CHAT] = 1000.0
	var chatting := await until(func() -> bool:
		return talker.state == Routine.State.CHATTING and talker._chat_left < 5.0, 60.0)
	check(chatting, "hij vindt iemand")
	if not chatting:
		return
	var one := talker._person
	var two := talker._partner._person
	for pair: Array in [[one, two], [two, one]]:
		var offset: Vector3 = pair[1].global_position - pair[0].global_position
		offset.y = 0.0
		check((-pair[0].global_basis.z).dot(offset.normalized()) > 0.9, "%s kijkt de ander aan" % pair[0].name)
		check(offset.length() > 0.5 and offset.length() < 2.6, "afstand %.2f" % offset.length())
		check(not pair[0].is_seated, "staat")
	var partner := talker._partner
	check(await until(func() -> bool: return partner.state == Routine.State.BUSY, 15.0), "collega gaat verder")


func test_vloeiend_zitten_en_opstaan() -> void:
	add_floor()
	var workstation: Workstation = WORKSTATION.instantiate()
	stage.add_child(workstation)
	var person := _add_person(Vector3(3, 0, 3))
	await steps(5)
	var heard := []
	person.sat_down.connect(func() -> void: heard.append("zit"))
	person.stood_up.connect(func() -> void: heard.append("staat"))
	person.arrived.connect(func() -> void: heard.append("aangekomen"))
	var seat := workstation.occupy()
	person.sit_down(seat, CharacterLook.Action.TYPE)
	var last := person.global_position
	var jump := 0.0
	for i in 400:
		await steps(1)
		jump = maxf(jump, last.distance_to(person.global_position))
		last = person.global_position
	check_equal(heard, ["zit"], "alleen sat_down")
	check(person.is_seated and person.global_position.distance_to(seat.origin) < 0.01, "zit op de stoel")
	check(jump < 0.1, "springt niet: %.2f m in een stap" % jump)

	person.walk_to(Vector3(-3, 0, 3))
	await steps(30)
	check_equal(heard, ["zit", "staat"], "eerst opstaan")
	check(person.global_position.x < -0.3, "staat aan de kant waar hij heen moet")
	check(await until(func() -> bool: return heard.has("aangekomen"), 10.0), "loopt daarna door")

	person.sit_at(seat)
	check(person.is_seated and person.global_position.is_equal_approx(seat.origin), "sit_at plaatst direct")
	person.act(CharacterLook.Action.TALK)
	await steps(40)
	check(not person.is_seated, "praten doet hij staand")


func test_onbruikbare_werkplek_wordt_overgeslagen() -> void:
	var spawner := _load_floor(21)
	var workers: Array[Person] = []
	for profile in spawner.spawn():
		if profile.job == StaffProfile.Job.EMPLOYEE and profile.personality == StaffProfile.Personality.NONE:
			workers.append(profile.person)
	# De een verliest zijn stoel, de ander vindt een dode op zijn plek.
	var workstation := Routine.of(workers[0])._stop.seat
	workstation.get_node("Chair").add_to_group("broken")
	var away := await until(func() -> bool: return not workers[1].is_seated, 60.0)
	check(away, "gaat van zijn plek")
	var body := _add_person(Vector3.ZERO)
	body.global_position = Routine.of(workers[1])._workstation_at(_desk_of(workers[1])).occupy().origin
	body.health.take_damage(INF, &"test")
	await until(func() -> bool: return not workers[0].is_seated, 60.0)
	var done := {workers[0]: {}, workers[1]: {}}
	for second in 120:
		await steps(60)
		for person: Person in done:
			var routine := Routine.of(person)
			# Bij overleg en lunch mag hij wel zitten.
			var at_desk := _flat_distance(person, _desk_of(person)) < 1.0
			check(not (person.is_seated and at_desk), "%s zit toch" % person.name)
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


func test_bewaker_gaat_na_alarm_verder() -> void:
	var spawner := _load_floor(4)
	var guard: Person
	for profile in spawner.spawn():
		if profile.job == StaffProfile.Job.GUARD:
			guard = profile.person
	var duty := RefCounted.new()
	check(guard.take_control(duty, 10), "alarm neemt de bewaker over")
	guard.walk_speed = 3.0
	guard.walk_to(Vector3(4, 0, 4.8))
	await steps(400)
	Events.alarm_cleared.emit()
	guard.release_control(duty)
	var seen := {}
	var back := await until(func() -> bool:
		if Routine.of(guard).state == Routine.State.BUSY:
			seen[Routine.of(guard).activity] = true
		return seen.has(Routine.GUARD_POST) and seen.has(Routine.PATROL), 120.0)
	check(back, "weer op post en op ronde, deed %s" % [seen.keys()])
	check(guard.walk_speed < 2.0, "loopt weer gewoon")
