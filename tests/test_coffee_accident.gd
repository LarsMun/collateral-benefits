extends TestCase
## Koffieautomaat: een klaargezet kopje of een ontkalkte automaat.

const PERSON := preload("res://people/person.tscn")
const MACHINE := preload("res://office/furniture/coffee_machine.tscn")
const ACCIDENT := preload("res://office/accidents/coffee/coffee_accident.tscn")
const FLOOR := preload("res://office/office_floor.tscn")
## Ruim genoeg voor ruiken en opdrinken.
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


## Iemand staat koffie te drinken.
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


func test_zonder_sabotage_gebeurt_er_niets() -> void:
	_setup()
	var person := _add_drinker()
	await steps(12 * 60)
	check(not person.health.is_dead, "gewone koffie")
	check(_dose_of(person) == null, "geen vergiftigd kopje")


func test_twee_sabotages_apart_te_kiezen() -> void:
	_setup()
	var cup: Sabotage = _accident.get_node("CupSabotage")
	var tap: Sabotage = _accident.get_node("DescaleSabotage")
	check_equal(cup.work_time, 0.9, "kopje is kort werk")
	check_equal(tap.work_time, 2.4, "ontkalken is lang werk")
	check(Reach.flat_distance(cup.global_position, tap.global_position) > 0.9, "duidelijk uit elkaar")
	cup.perform(_accident)
	check(tap.can_perform(), "daarna kan de ander nog")
	tap.perform(_accident)
	check_equal(_accident.phase, Accident.Phase.ARMED, "automaat op scherp")
	check_equal(_accident.cup.phase, Accident.Phase.ARMED, "kopje op scherp")


func test_kopje_treft_er_precies_een() -> void:
	_setup()
	_sabotage("Cup")
	var first := _add_drinker()
	check(await until(_swallowed(first), DRINK_TIME), "eerste drinkt het op")
	check(not first.health.is_dead, "valt niet meteen om")
	_leave(first)
	var second := _add_drinker()
	await steps(int(DRINK_TIME * 60))
	check(first.health.is_dead, "eerste is er geweest")
	check_equal(first.health.last_cause, &"coffee", "oorzaak")
	check(_dose_of(second) == null, "tweede krijgt gewone koffie")
	await steps(6 * 60)
	check(not second.health.is_dead, "tweede leeft")
	check(not (_accident.get_node("CupSabotage") as Sabotage).can_perform(), "kopje is op")


func test_automaat_treft_er_drie_en_is_dan_leeg() -> void:
	_setup()
	_sabotage("Descale")
	var people: Array[Person] = []
	for i in 3:
		var person := _add_drinker()
		people.append(person)
		check(await until(_swallowed(person), DRINK_TIME), "slachtoffer %d drinkt" % i)
		_leave(person, Vector3(4 - 4 * i, 0, 5))
	check_equal(_accident.phase, Accident.Phase.DONE, "automaat leeg")
	check_equal(_accident._popup.current_text(), CoffeeAccident.EMPTY_TEXT, "melding")
	var late := _add_drinker()
	await steps(int((DRINK_TIME + FINALE_TIME) * 60))
	for person in people:
		check(person.health.is_dead, "alle drie zijn er geweest")
	check(not late.health.is_dead, "de vierde leeft")
	check(not (_accident.get_node("DescaleSabotage") as Sabotage).can_perform(), "niet nog eens")


func test_werking_komt_later_en_ergens_anders() -> void:
	_setup()
	_accident.delay_range = Vector2(4.0, 8.0)
	_sabotage("Cup")
	var person := _add_drinker()
	await until(_swallowed(person), DRINK_TIME)
	var dose := _dose_of(person)
	check(dose.delay >= 4.0 and dose.delay <= 8.0, "wachttijd")
	_leave(person)
	await steps(int(3.9 * 60))
	check(not person.health.is_dead, "loopt eerst gewoon weg")
	check(person.global_position.distance_to(_spot.global_position) > 2.0, "is ergens anders")
	check(dose.global_position.distance_to(person.global_position) < 0.1, "ongeval loopt mee")
	check(await until(_is_dead(person), 9.0), "daarna de klap")
	var furthest := 0.0
	var highest := 0.0
	while not dose._flight.is_done():
		await get_tree().physics_frame
		furthest = maxf(furthest, dose.global_position.distance_to(person.global_position))
		highest = maxf(highest, person.look.bone_position("Torso").y)
	check(furthest < 0.6, "ongeval blijft bij het slachtoffer (%.2f)" % furthest)
	check(highest > 1.8, "vliegt door de ruimte (%.2f)" % highest)
	for bone: String in ["Head", "Hips", "Foot.L"]:
		check(absf(person.look.bone_position(bone).y) < 0.25, "%s ligt plat" % bone)


func test_herstellen_voor_de_slok_redt() -> void:
	for kind: String in ["Cup", "Descale"]:
		_setup()
		var sabotage := _sabotage(kind)
		var person := _add_drinker()
		await steps(2 * 60)
		check(_dose_of(person) != null, "staat te ruiken")
		sabotage.restore()
		await steps(12 * 60)
		check(not person.health.is_dead, kind + ": niets aan de hand")
		check(sabotage.can_perform(), kind + ": kan opnieuw")
		for child in stage.get_children():
			child.free()


func test_herstellen_na_de_slok_is_te_laat() -> void:
	_setup()
	var sabotage := _sabotage("Descale")
	var person := _add_drinker()
	await until(_swallowed(person), DRINK_TIME)
	sabotage.restore()
	check(await until(_is_dead(person), FINALE_TIME), "hij had het al op")
	var next := _add_drinker()
	_spot.occupant = next
	await steps(int((DRINK_TIME + 5.0) * 60))
	check(not next.health.is_dead, "de volgende drinkt gewone koffie")


func test_weglopen_voor_de_slok() -> void:
	_setup()
	_sabotage("Cup")
	var person := _add_drinker()
	await steps(2 * 60)
	_leave(person)
	await steps(6 * 60)
	check(not person.health.is_dead, "niets gedronken")
	check_equal(_accident.cup.phase, Accident.Phase.ARMED, "kopje staat er nog")
	var next := _add_drinker()
	check(await until(_is_dead(next), DRINK_TIME + FINALE_TIME), "voor de volgende")


func test_al_overleden_geeft_geen_tweede_dood() -> void:
	_setup()
	_sabotage("Cup")
	var struck: Array = []
	var deaths: Array = []
	var on_struck := func(accident: Accident, _victims: Array[Node3D]) -> void: struck.append(accident)
	var on_death := func(person: Person, _cause: StringName) -> void: deaths.append(person)
	Events.accident_struck.connect(on_struck)
	Events.person_died.connect(on_death)
	# Eén keer tijdens het lopen, één keer tijdens het opzwellen.
	for wait: float in [0.5, 1.8]:
		var person := _add_drinker()
		await until(_swallowed(person), DRINK_TIME)
		await steps(int(wait * 60))
		person.health.take_damage(INF, &"computer")
		await steps(6 * 60)
		check_equal(person.health.last_cause, &"computer", "andere oorzaak blijft staan")
		check_equal(_dose_of(person).phase, Accident.Phase.DONE, "koffie is klaar met hem")
		_spot.release(person)
		person.free()
		_accident.cup.phase = Accident.Phase.ARMED # nog een kopje
	Events.accident_struck.disconnect(on_struck)
	Events.person_died.disconnect(on_death)
	check_equal(struck.size(), 0, "geen klap meer")
	check_equal(deaths.size(), 2, "ieder gaat één keer dood")


func test_plas_geleidt_stroom() -> void:
	_setup()
	_sabotage("Cup")
	var person := _add_drinker()
	check(await until(_is_dead(person), DRINK_TIME + FINALE_TIME), "klap")
	var flight := _dose_of(person)._flight
	check(await until(func() -> bool: return flight.spill != null, 6.0), "er ligt een plas")
	check(flight.spill.has_trait(Traits.Type.WET), "nat")
	var source := Reactive.new()
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	source.add_child(collision)
	source.traits = [Traits.Type.POWERED]
	source.position = flight.spill.global_position
	stage.add_child(source)
	await steps(10)
	check(flight.spill.has_trait(Traits.Type.POWERED), "staat onder stroom")


func test_vliegt_niet_door_een_muur() -> void:
	_setup()
	for wall: Array in [[Vector3(0, 1.5, 3.2), Vector3(6, 3, 0.2)], [Vector3(1.8, 1.5, 0), Vector3(0.2, 3, 8)],
			[Vector3(-1.8, 1.5, 0), Vector3(0.2, 3, 8)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = wall[1]
		body.add_child(shape)
		body.position = wall[0]
		stage.add_child(body)
	_sabotage("Cup")
	var person := _add_drinker()
	check(await until(_is_dead(person), DRINK_TIME + FINALE_TIME), "klap")
	var dose := _dose_of(person)
	while not dose._flight.is_done():
		await get_tree().physics_frame
		var belly := person.look.bone_position("Torso")
		if absf(belly.x) > 1.75 or belly.z > 3.15:
			check(false, "buik door de muur (%s)" % belly)
			return
	for bone: String in ["Head", "Hips"]:
		var at := person.look.bone_position(bone)
		check(absf(at.x) < 1.7 and at.z < 3.1, "%s binnen de muren (%s)" % [bone, at])


func test_teksten() -> void:
	check(CoffeeAccident.REPORTS.size() >= 5, "genoeg meldingen")
	for text in CoffeeAccident.REPORTS:
		check(text.contains("{naam}"), "naam ontbreekt: " + text)


func test_demo_loopt() -> void:
	var demo: Node3D = load("res://office/accidents/coffee/coffee_demo.tscn").instantiate()
	stage.add_child(demo)
	var accident: CoffeeAccident = demo.get_node("CoffeeMachine/CoffeeAccident")
	check(await until(func() -> bool: return not accident._served.is_empty() \
			and accident._served[0].health.is_dead, 20.0), "demo eindigt raak")


# --- Op de echte verdieping ---

func _load_floor(staff_seed: int) -> Array[StaffProfile]:
	stage.add_child(FLOOR.instantiate())
	var spawner := StaffSpawner.new()
	spawner.autostart = false
	spawner.staff_seed = staff_seed
	stage.add_child(spawner)
	await steps(5)
	_accident = ACCIDENT.instantiate()
	stage.find_child("CoffeeMachine", true, false).add_child(_accident)
	return spawner.spawn()


func test_speler_kan_bij_beide_plekken() -> void:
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
		check(Reach.flat_distance(consultant.global_position, sabotage.global_position) < Pencil.REACH, kind + " binnen bereik")
		var pencil: Pencil = consultant.find_children("*", "Pencil", true, false)[0]
		check_equal(pencil._nearest_sabotage(), sabotage, kind + " is hier de eerste keus")


func test_in_het_echte_dagritme() -> void:
	var profiles := await _load_floor(11)
	_sabotage("Descale")
	var victims: Array[Person] = []
	var on_struck := func(_accident_: Accident, struck: Array[Node3D]) -> void: victims.append(struck[0])
	Events.accident_struck.connect(on_struck)
	check(await until(func() -> bool: return victims.size() >= 1, 300.0), "eerste binnen 5 minuten")
	check(await until(func() -> bool: return victims.size() >= 3, 600.0), "alle drie")
	Events.accident_struck.disconnect(on_struck)
	if victims.is_empty():
		return
	check_equal(victims[0].profile.personality, StaffProfile.Personality.COFFEE, "de koffieverslaafde komt het eerst")
	check_equal(_accident.phase, Accident.Phase.DONE, "automaat leeg")
	# De rest gaat gewoon door.
	var changes: Dictionary[Person, int] = {}
	for profile in profiles:
		if not profile.person.health.is_dead:
			changes[profile.person] = 0
			Routine.of(profile.person).activity_changed.connect(
					func(_id: StringName) -> void: changes[profile.person] += 1)
	check_equal(changes.size(), profiles.size() - 3, "verder is iedereen er nog")
	await steps(90 * 60)
	for person in changes:
		check(changes[person] > 0, "%s staat stil" % person.display_name)
	check_equal(victims.size(), 3, "geen vierde slachtoffer")
