extends TestCase
## Coffee machine: a prepared cup or a descaled machine.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const PERSON := preload("res://people/person.tscn")
const MACHINE := preload("res://world/furniture/coffee_machine.tscn")
const ACCIDENT := preload("res://accidents/coffee/coffee_accident.tscn")
const FLOOR := preload("res://office/office_floor.tscn")
## Long enough for smelling and drinking up.
const DRINK_TIME := 7.0
const FINALE_TIME := 9.0

var _accident: CoffeeAccident
var _spot: Spot


func _setup() -> void:
	add_floor()
	var machine: Node3D = MACHINE.instantiate()
	stage.add_child(machine)
	_spot = Spot.new()
	_spot.kind = Spot.Kind.COFFEE
	_spot.position = Vector3(0, 0, 1.4)
	stage.add_child(_spot)
	_accident = ACCIDENT.instantiate()
	_accident.delay_range = Vector2(1.0, 1.0)
	machine.add_child(_accident)


func _sabotage(kind: String) -> Sabotage:
	var sabotage: Sabotage = _accident.get_node(kind + "Sabotage")
	sabotage.perform(_accident)
	return sabotage


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


## Someone is drinking coffee.
func _add_drinker() -> Person:
	var person := _add_person(_spot.position)
	_pour_for(person)
	return person


func _pour_for(person: Person) -> void:
	_spot.claim(person)
	person.act(CharacterLook.Action.DRINK)


func _leave(person: Person, to := Vector3(4, 0, 4)) -> void:
	_spot.release(person)
	person.walk_to(to)


func _dose_of(person: Person) -> CoffeeDose:
	for child in _accident.get_children():
		if child is CoffeeDose and child._person == person:
			return child
	return null


func _swallowed(person: Person) -> Callable:
	return func() -> bool: return _accident._served.has(person)


func _is_dead(person: Person) -> Callable:
	return func() -> bool: return person.health.is_dead


func test_without_sabotage_nothing_happens() -> void:
	_setup()
	var person := _add_drinker()
	await steps(12 * 60)
	check(not person.health.is_dead, "ordinary coffee")
	check(_dose_of(person) == null, "no poisoned cup")


func test_two_sabotages_can_be_chosen_apart() -> void:
	_setup()
	var cup: Sabotage = _accident.get_node("CupSabotage")
	var tap: Sabotage = _accident.get_node("DescaleSabotage")
	check_equal(cup.work_time, 0.9, "cup is short work")
	check_equal(tap.work_time, 2.4, "descaling is long work")
	check(Reach.flat_distance(cup.global_position, tap.global_position) > 0.9, "clearly apart")
	cup.perform(_accident)
	check(tap.can_perform(), "then the other is still possible")
	tap.perform(_accident)
	check_equal(_accident.phase, Accident.Phase.ARMED, "machine armed")
	check_equal(_accident.cup.phase, Accident.Phase.ARMED, "cup armed")


func test_cup_strikes_exactly_one() -> void:
	_setup()
	_sabotage("Cup")
	var first := _add_drinker()
	check(await until(_swallowed(first), DRINK_TIME), "first drinks it up")
	check(not first.health.is_dead, "does not fall over at once")
	_leave(first)
	var second := _add_drinker()
	await steps(int(DRINK_TIME * 60))
	check(first.health.is_dead, "first one is done for")
	check_equal(first.health.last_cause, &"coffee", "cause")
	check(_dose_of(second) == null, "second gets ordinary coffee")
	await steps(6 * 60)
	check(not second.health.is_dead, "second lives")
	check(not (_accident.get_node("CupSabotage") as Sabotage).can_perform(), "cup is used up")


func test_machine_strikes_three_and_is_then_empty() -> void:
	_setup()
	_sabotage("Descale")
	var people: Array[Person] = []
	for i in 3:
		var person := _add_drinker()
		people.append(person)
		check(await until(_swallowed(person), DRINK_TIME), "victim %d drinks" % i)
		_leave(person, Vector3(4 - 4 * i, 0, 5))
	check_equal(_accident.phase, Accident.Phase.DONE, "machine empty")
	check_equal(_accident._popup.current_text(), Texts.one("COFFEE_EMPTY"), "message")
	var late := _add_drinker()
	await steps(int((DRINK_TIME + FINALE_TIME) * 60))
	for person in people:
		check(person.health.is_dead, "all three are done for")
	check(not late.health.is_dead, "the fourth lives")
	check(not (_accident.get_node("DescaleSabotage") as Sabotage).can_perform(), "not again")


func test_effect_comes_later_and_elsewhere() -> void:
	_setup()
	_accident.delay_range = Vector2(4.0, 8.0)
	_sabotage("Cup")
	var person := _add_drinker()
	await until(_swallowed(person), DRINK_TIME)
	var dose := _dose_of(person)
	check(dose.delay >= 4.0 and dose.delay <= 8.0, "delay")
	_leave(person)
	await steps(int(3.9 * 60))
	check(not person.health.is_dead, "first just walks away")
	check(person.global_position.distance_to(_spot.global_position) > 2.0, "is somewhere else")
	check(dose.global_position.distance_to(person.global_position) < 0.1, "accident walks along")
	check(await until(_is_dead(person), 9.0), "then the blow")
	var place := person.global_position
	check(await until(dose.is_collapsed, 5.0), "collapses")
	await steps(30)
	check(person.look.scale.is_equal_approx(CoffeeDose.FLAT), "lies down flat, not a heap (%s)" % person.look.scale)
	check(person.global_position.distance_to(place) < 0.1, "lies where he collapsed")
	check(dose.global_position.distance_to(person.global_position) < 0.6, "accident stays with the victim")
	for bone: String in ["Head", "Hips", "Foot.L"]:
		check(absf(person.look.bone_position(bone).y) < 0.3, "%s lies flat" % bone)


func test_restoring_before_the_sip_saves() -> void:
	for kind: String in ["Cup", "Descale"]:
		_setup()
		var sabotage := _sabotage(kind)
		var person := _add_drinker()
		await steps(2 * 60)
		check(_dose_of(person) != null, "is smelling it")
		sabotage.restore()
		await steps(12 * 60)
		check(not person.health.is_dead, kind + ": nothing wrong")
		check(sabotage.can_perform(), kind + ": can be done again")
		for child in stage.get_children():
			child.free()


func test_restoring_after_the_sip_is_too_late() -> void:
	_setup()
	var sabotage := _sabotage("Descale")
	var person := _add_drinker()
	await until(_swallowed(person), DRINK_TIME)
	sabotage.restore()
	check(await until(_is_dead(person), FINALE_TIME), "he had already drunk it")
	var next := _add_drinker()
	_spot.occupant = next
	await steps(int((DRINK_TIME + 5.0) * 60))
	check(not next.health.is_dead, "the next one drinks ordinary coffee")


func test_walking_away_before_the_sip() -> void:
	_setup()
	_sabotage("Cup")
	var person := _add_drinker()
	await steps(2 * 60)
	_leave(person)
	await steps(6 * 60)
	check(not person.health.is_dead, "nothing drunk")
	check_equal(_accident.cup.phase, Accident.Phase.ARMED, "cup is still there")
	var next := _add_drinker()
	check(await until(_is_dead(next), DRINK_TIME + FINALE_TIME), "for the next one")


func test_already_dead_gives_no_second_death() -> void:
	_setup()
	_sabotage("Cup")
	var struck: Array = []
	var deaths: Array = []
	var on_struck := func(accident: Accident, _victims: Array[Node3D]) -> void: struck.append(accident)
	var on_death := func(person: Person, _cause: StringName) -> void: deaths.append(person)
	Events.accident_struck.connect(on_struck)
	PeopleEvents.person_died.connect(on_death)
	# Once while walking, once while swelling up.
	for wait: float in [0.5, 1.8]:
		var person := _add_drinker()
		await until(_swallowed(person), DRINK_TIME)
		await steps(int(wait * 60))
		person.health.take_damage(INF, &"computer")
		await steps(6 * 60)
		check_equal(person.health.last_cause, &"computer", "other cause stays")
		check_equal(_dose_of(person).phase, Accident.Phase.DONE, "coffee is done with him")
		_spot.release(person)
		person.free()
		_accident.cup.phase = Accident.Phase.ARMED # another cup
	Events.accident_struck.disconnect(on_struck)
	PeopleEvents.person_died.disconnect(on_death)
	check_equal(struck.size(), 0, "no more blow")
	check_equal(deaths.size(), 2, "each dies once")


func test_puddle_conducts_power() -> void:
	_setup()
	_sabotage("Cup")
	var person := _add_drinker()
	check(await until(_is_dead(person), DRINK_TIME + FINALE_TIME), "blow")
	var dose := _dose_of(person)
	check(await until(func() -> bool: return dose.spill != null, 6.0), "there is a puddle")
	check(dose.spill.has_trait(Traits.Type.WET), "wet")
	var source := Reactive.new()
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	source.add_child(collision)
	source.traits = [Traits.Type.POWERED]
	source.position = dose.spill.global_position
	stage.add_child(source)
	await steps(10)
	check(dose.spill.has_trait(Traits.Type.POWERED), "is live")


func test_sack_stays_when_dragged_and_hidden() -> void:
	_setup()
	_sabotage("Cup")
	var person := _add_drinker()
	await until(_swallowed(person), DRINK_TIME)
	_leave(person)
	check(await until(_is_dead(person), FINALE_TIME), "blow")
	var dose := _dose_of(person)
	check(await until(dose.is_collapsed, 5.0), "collapses")
	await steps(20)
	var place := person.look.bone_position("Torso")
	var sack := person.look.scale
	PeopleClips.play(person.look, PeopleClips.DRAGGED, 0.3)
	person.global_position += Vector3(2.0, 0, 0)
	await steps(60)
	PeopleClips.finish(person.look)
	person.is_hidden = true
	await steps(4 * 60)
	check(person.look.scale.is_equal_approx(sack), "still a sack (%s)" % person.look.scale)
	check(is_equal_approx(dose._look.sack, 1.0), "no bones")
	check(Reach.flat_distance(dose._bleed_at, place) < 0.6, "puddle where he collapsed")
	check(Reach.flat_distance(dose.spill.global_position, place) < 0.6, "spill where he collapsed")


func test_every_collapse_differs() -> void:
	var dose: CoffeeDose = CoffeeAccident.DOSE.instantiate()
	var sides := {}
	var paces: Array[float] = []
	for i in 30:
		var choice := dose.choose_variation()
		sides[choice[0]] = true
		paces.append(choice[1])
	dose.free()
	check_equal(sides.size(), 2, "sometimes left first, sometimes right")
	check(paces.max() - paces.min() > 0.05, "tempo varies")


## In a corner, against the walls: he folds up without going through them.
func test_collapses_inside_walls() -> void:
	_setup()
	for wall: Array in [[Vector3(0, 1.5, 2.2), Vector3(6, 3, 0.2)], [Vector3(0.7, 1.5, 0), Vector3(0.2, 3, 8)],
			[Vector3(-0.7, 1.5, 0), Vector3(0.2, 3, 8)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = wall[1]
		body.add_child(shape)
		body.position = wall[0]
		stage.add_child(body)
	_sabotage("Cup")
	var person := _add_drinker()
	check(await until(_is_dead(person), DRINK_TIME + FINALE_TIME), "blow")
	var dose := _dose_of(person)
	check(await until(dose.is_collapsed, 4.0), "collapses")
	await steps(30)
	for bone: String in ["Head", "Hips", "Foot.L", "Foot.R", "Wrist.L", "Wrist.R"]:
		var at := person.look.bone_position(bone)
		check(absf(at.x) < 0.62 and at.z < 2.12, "%s inside the walls (%s)" % [bone, at])


func test_demo_runs() -> void:
	var demo: Node3D = load("res://accidents/coffee/coffee_demo.tscn").instantiate()
	stage.add_child(demo)
	var accident: CoffeeAccident = demo.get_node("CoffeeMachine/CoffeeAccident")
	check(await until(func() -> bool: return not accident._served.is_empty() \
			and accident._served[0].health.is_dead, 20.0), "demo ends with a hit")


# --- On the real floor ---

func _load_floor(staff_seed: int) -> Array[StaffProfile]:
	var level: Node3D = FLOOR.instantiate()
	without_cutaway(level)
	stage.add_child(level)
	pocket_pencil(get_tree().get_first_node_in_group("player"))
	var spawner := StaffSpawner.new()
	spawner.staff = OFFICE_STAFF
	spawner.autostart = false
	spawner.staff_seed = staff_seed
	stage.add_child(spawner)
	await steps(5)
	_accident = ACCIDENT.instantiate()
	stage.find_child("CoffeeMachine", true, false).add_child(_accident)
	return spawner.spawn()


func test_player_can_reach_both_places() -> void:
	await _load_floor(3)
	var consultant := get_tree().get_first_node_in_group("player") as Consultant
	var map := consultant.get_world_3d().navigation_map
	await until(func() -> bool: return NavigationServer3D.map_get_closest_point(map, _accident.global_position) != Vector3.ZERO, 5.0)
	for kind: String in ["Cup", "Descale"]:
		var sabotage: Sabotage = _accident.get_node(kind + "Sabotage")
		var other: Sabotage = _accident.get_node(("Descale" if kind == "Cup" else "Cup") + "Sabotage")
		var side := (sabotage.global_position - other.global_position) * Vector3(0.3, 0, 0.3)
		var wanted := sabotage.global_position + _accident.global_basis.z * 0.6 + side
		var place := NavigationServer3D.map_get_closest_point(map, wanted)
		consultant.global_position = Vector3(place.x, 0.05, place.z)
		await steps(10)
		check(Reach.flat_distance(consultant.global_position, sabotage.global_position) < Pencil.REACH, kind + " within reach")
		var pencil: Pencil = consultant.find_children("*", "Pencil", true, false)[0]
		check_equal(pencil._nearest_sabotage(), sabotage, kind + " is the first choice here")


func test_in_the_real_routine() -> void:
	var profiles := await _load_floor(11)
	_sabotage("Descale")
	var victims: Array[Person] = []
	var on_struck := func(_accident_: Accident, struck: Array[Node3D]) -> void: victims.append(struck[0])
	Events.accident_struck.connect(on_struck)
	check(await until(func() -> bool: return victims.size() >= 1, 300.0), "first within 5 minutes")
	check(await until(func() -> bool: return victims.size() >= 3, 600.0), "all three")
	Events.accident_struck.disconnect(on_struck)
	if victims.is_empty():
		return
	check_equal(victims[0].profile.personality, StaffProfile.Personality.COFFEE, "the coffee addict comes first")
	check_equal(_accident.phase, Accident.Phase.DONE, "machine empty")
	# The rest just carries on.
	var changes: Dictionary[Person, int] = {}
	for profile in profiles:
		if not profile.person.health.is_dead:
			changes[profile.person] = 0
			Routine.of(profile.person).activity_changed.connect(
					func(_id: StringName) -> void: changes[profile.person] += 1)
	check_equal(changes.size(), profiles.size() - 3, "otherwise everyone is still there")
	await steps(90 * 60)
	for person in changes:
		check(changes[person] > 0, "%s stands still" % person.display_name)
	check_equal(victims.size(), 3, "no fourth victim")
