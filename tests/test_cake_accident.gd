extends TestCase
## Traktatiemoment en de opgewaardeerde taart.

const LEVEL := preload("res://office/play_office.tscn")
const ACCIDENT := preload("res://office/accidents/cake/cake_accident.tscn")
const DEMO := preload("res://office/accidents/cake/cake_demo.tscn")
const PERSON := preload("res://people/person.tscn")

var _level: Node3D
var _treat: TreatBreak
var _accident: CakeAccident
var _heard: Array[String] = []


## Het echte level, met taart en traktatie erbij.
func _load_level(level_seed: int, first_after: float) -> void:
	_heard.clear()
	_level = LEVEL.instantiate()
	_level.get_node("Round").set("with_furniture_accidents", false)
	(_level.get_node("Staff") as StaffSpawner).staff_seed = level_seed
	(_level.get_node("Assignment") as Assignment).random_seed = level_seed
	_treat = TreatBreak.new()
	_treat.random_seed = level_seed
	_treat.first_after = first_after
	_level.add_child(_treat)
	stage.add_child(_level)
	# Vervangt OfficeRound, als die de taart later zelf ophangt.
	var cake := _level.get_node("Floor/Rooms/Kantine/Furniture/Cake")
	_accident = cake.get_node_or_null("CakeAccident")
	if _accident == null:
		_accident = ACCIDENT.instantiate()
		cake.add_child(_accident)
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 13, 10.0)
	await until(func() -> bool: return Routine.of(_staff()[0])._has_paths(), 10.0)


## Kale kamer met de demo: alles staat vlak bij de tafel.
func _load_demo(sabotaged: bool) -> void:
	var demo: Node3D = DEMO.instantiate()
	stage.add_child(demo)
	_treat = demo.get_node("TreatBreak")
	_accident = demo.get_node("Kantine/Furniture/Cake/CakeAccident")
	if not sabotaged:
		(_accident.get_node("Sabotage") as Sabotage).restore()


func _staff() -> Array[Person]:
	var result: Array[Person] = []
	result.assign(get_tree().get_nodes_in_group("staff"))
	return result


func _dead() -> Array[Person]:
	return _staff().filter(func(person: Person) -> bool: return person.health.is_dead)


func _reach_stage(stage_wanted: TreatBreak.Stage, seconds: float) -> bool:
	return await until(func() -> bool: return _treat.stage == stage_wanted, seconds)


func test_onschuldig_moment_loopt_goed_af() -> void:
	await _load_level(11, 20.0)
	check(await _reach_stage(TreatBreak.Stage.ANNOUNCED, 6.0), "15 seconden vooraf aangekondigd")
	check(_treat._clock < 6.0, "op tijd")
	check(_treat.attending().is_empty(), "nog niemand onderweg")
	check(await _reach_stage(TreatBreak.Stage.CHEERING, 65.0), "ze komen samen")
	var guests := _treat.attending()
	check(guests.size() >= 4 and guests.size() <= 5, "%d gasten" % guests.size())
	for person in guests:
		check(person.profile.job != StaffProfile.Job.GUARD, "de bewaker blijft op zijn post")
		check(CakeClips.is_playing(person.look, CakeClips.CLAP), "%s klapt" % person.name)
		var offset := _treat.center() - person.global_position
		check(absf(offset.length() - TreatBreak.RING_RADIUS) < 0.5, "in de kring, op %.2f m" % offset.length())
		for other in guests:
			check(other == person or other.global_position.distance_to(person.global_position) > 0.35, "niet in elkaar")
	check(_treat.eaters.is_empty(), "nog niet gegeten")
	check(await until(func() -> bool: return _treat.eaters.size() == guests.size(), 8.0), "iedereen eet")
	check(await _reach_stage(TreatBreak.Stage.WAITING, 15.0), "het is een keer klaar")
	check(_dead().is_empty(), "iedereen leeft")
	check_equal(_accident.phase, Accident.Phase.IDLE, "taart is gewoon taart")
	check(get_tree().get_nodes_in_group("staff").all(func(person: Person) -> bool:
		return not CakeClips.is_playing(person.look, CakeClips.EAT)), "niemand kauwt door")
	var working := await until(func() -> bool:
		return guests.all(func(person: Person) -> bool:
			return Routine.of(person).state == Routine.State.BUSY and Routine.of(person).activity != Routine.TREAT), 90.0)
	check(working, "iedereen is weer ergens mee bezig")
	check(_treat._next - 20.0 >= 210.0 and _treat._next - 20.0 <= 240.0, "volgende keer na %.0f s" % (_treat._next - 20.0))


func test_niemand_eet_buiten_het_moment() -> void:
	await _load_level(12, 1000.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	for second in 90:
		await steps(60)
		check(_staff().all(func(person: Person) -> bool:
			return Routine.of(person).activity != Routine.TREAT), "iemand staat bij de taart")
	check(_treat.eaters.is_empty() and _dead().is_empty(), "niemand at, niemand viel")
	check_equal(_accident.phase, Accident.Phase.ARMED, "de taart wacht")


func test_na_sabotage_valt_precies_wie_at() -> void:
	await _load_level(11, 20.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	var near := {"seen": false}
	var listener := func(accident: Accident, phase: Accident.Phase) -> void:
		if accident == _accident and phase == Accident.Phase.NEAR_MISS:
			near.seen = true
			check(_dead().is_empty(), "bij de eerste hap valt niemand")
	Events.accident_phase_changed.connect(listener)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 110.0), "de tweede hap is raak")
	Events.accident_phase_changed.disconnect(listener)
	check(near.seen, "eerst een boer")
	var eaters := _accident._eaters
	var domino: CakeDomino = _accident.get_node("Domino")
	check(await until(func() -> bool: return domino.is_done, 12.0), "alles ligt")
	check_equal(_dead().size(), eaters.size(), "aantal slachtoffers")
	for person in eaters:
		check(person.health.is_dead and person.health.last_cause == &"cake", "%s at en viel" % person.name)
		check(absf(person.global_position.y) < 0.1, "%s ligt niet in de lucht" % person.name)
		for bone: String in ["Head", "Hips"]:
			check(OfficeRoom.at(get_tree(), person.look.bone_position(bone)) == OfficeRoom.at(get_tree(), _accident.global_position),
					"%s blijft in de kantine" % person.name)
	check(domino.starts.size() >= 4, "om de beurt")
	for i in range(2, domino.starts.size()):
		check(domino.starts[i] - domino.starts[i - 1] < domino.starts[i - 1] - domino.starts[i - 2], "steeds sneller")
	var last := _accident._order[-1]
	var head := last.look.bone_position("Head") - _accident.global_position
	check(Vector2(head.x, head.z).length() < 0.3 and head.y > 0.0, "de laatste ligt in de taart (%s)" % head)
	check_equal(_treat.stage, TreatBreak.Stage.CLOSED, "er komt geen volgende traktatie")
	# De rest van het kantoor draait door.
	var alive := _staff().filter(func(person: Person) -> bool: return not person.health.is_dead)
	var from: Dictionary[Person, Vector3] = {}
	var moved: Dictionary[Person, bool] = {}
	for person: Person in alive:
		from[person] = person.global_position
	for second in 90:
		await steps(60)
		for person: Person in alive:
			if person.global_position.distance_to(from[person]) > 0.5:
				moved[person] = true
	check_equal(moved.size(), alive.size(), "iedereen die leeft loopt nog rond")


## Met de gewone tijden van het spel.
func test_vanzelf_binnen_vijf_minuten() -> void:
	await _load_level(13, 120.0)
	(_accident.get_node("Sabotage") as Sabotage).perform(null)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 300.0), "gebeurt vanzelf")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 12.0), "alles ligt")
	check(_dead().size() >= 3, "%d slachtoffers" % _dead().size())


func test_wie_later_wegloopt_viel_toch_want_hij_at() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _treat.eaters.size() == 5, 25.0), "vijf eters")
	await steps(150)
	var runner := _treat.eaters[0]
	runner.take_control(self, 20)
	runner.walk_to(runner.global_position + Vector3(-1.5, 0, 1.5))
	var late := PERSON.instantiate() as Person
	stage.add_child(late)
	late.global_position = _accident.cake.global_position * Vector3(1, 0, 1) + Vector3(-2.6, 0, 1.0)
	check(await until(func() -> bool: return runner.health.is_dead, 20.0), "weglopen helpt niet meer")
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 10.0), "alles ligt")
	check(not late.health.is_dead, "wie erbij stond zonder te eten, leeft")
	check(late.controller == null, "en is weer vrij na de schrik")


func test_herstellen_maakt_de_taart_weer_gewoon() -> void:
	_load_demo(true)
	check(await _reach_stage(TreatBreak.Stage.EATING, 25.0), "ze eten")
	await steps(100)
	(_accident.get_node("Sabotage") as Sabotage).restore()
	check(await _reach_stage(TreatBreak.Stage.WAITING, 15.0), "moment loopt af")
	await steps(120)
	check(_dead().is_empty(), "iedereen leeft")
	check(not _accident._light.visible, "de kaarsen branden weer gewoon")


func test_dode_en_verdwenen_gasten_houden_niets_op() -> void:
	for sabotaged: bool in [false, true]:
		_load_demo(sabotaged)
		check(await _reach_stage(TreatBreak.Stage.GATHERING, 5.0), "ze gaan op weg")
		await steps(20)
		var guests := _staff()
		guests[0].health.take_damage(INF, &"test")
		guests[1].queue_free()
		check(await _reach_stage(TreatBreak.Stage.EATING, 60.0), "de rest begint gewoon")
		check(await until(func() -> bool: return _treat.eaters.size() == 3, 5.0), "drie eters")
		var survivor := _treat.eaters[0]
		var killed := _treat.eaters[1]
		_treat.eaters[2].queue_free()
		await steps(2)
		killed.health.take_damage(INF, &"test")
		if sabotaged:
			check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 25.0), "de laatste valt")
			check_equal(survivor.health.last_cause, &"cake", "door de taart")
			check_equal(killed.health.last_cause, &"test", "wie al dood was, niet nog eens")
		else:
			check(await _reach_stage(TreatBreak.Stage.WAITING, 20.0), "moment loopt af")
			check(not survivor.health.is_dead, "de laatste gast leeft")
		for child in stage.get_children():
			child.free()
		await steps(2)


## Valt degene weg bij wie het begon, dan wacht de taart gewoon op de volgende hap.
func test_eerste_eter_valt_weg() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _treat.eaters.size() == 5, 25.0), "vijf eters")
	await steps(10)
	_treat.eaters[0].free()
	await steps(120)
	check_equal(_accident.phase, Accident.Phase.ARMED, "weer op scherp")
	check(await _reach_stage(TreatBreak.Stage.WAITING, 20.0), "moment loopt af")
	check(_dead().is_empty(), "de rest leeft tot de volgende traktatie")


func test_gast_verdwijnt_tijdens_de_domino() -> void:
	_load_demo(true)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 40.0), "raak")
	var order := _accident._order.duplicate()
	order[1].free()
	order[-1].free()
	check(await until(func() -> bool: return _accident.get_node("Domino").is_done, 15.0), "loopt door")
	check_equal(_dead().size(), 3, "de anderen vallen")


## Gemiddeld minstens eens per twee keer, dus nooit twee keer achter elkaar afwezig.
func test_doelwit_komt_vaak_genoeg() -> void:
	await _load_level(11, 1000.0)
	var target := _treat._target()
	check(target != null, "er is een doelwit")
	var missed := 0
	var came := 0
	for i in 40:
		var guests := _treat._choose_guests()
		check(guests.size() >= 4 and guests.size() <= 5, "aantal gasten")
		if guests.has(target):
			came += 1
			missed = 0
		else:
			missed += 1
		check(missed < 2, "twee keer achter elkaar gemist")
	check(came >= 20 and came < 40, "%d van de 40 keer" % came)


func test_speler_kan_erbij() -> void:
	await _load_level(11, 1000.0)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var sabotage: Sabotage = _accident.get_node("Sabotage")
	for spot in Spot.of_kind(get_tree(), Spot.Kind.CAKE):
		player.global_position = spot.global_position + Vector3(0, 0, -0.35)
		await steps(20)
		var distance := Reach.flat_distance(player.global_position, sabotage.global_position)
		check(player.pencil._can_reach(sabotage), "speler staat op %.2f m" % distance)


func test_teksten() -> void:
	check(CakeAccident.REPORTS.size() >= 5, "genoeg meldingen")
	for text in CakeAccident.REPORTS:
		check(text.contains("{naam}"), "naam ontbreekt: " + text)
	for text in TreatBreak.INVITATIONS:
		check(text.contains("{van}") and text.contains("{tot}"), "tijd ontbreekt: " + text)
	check_equal(TreatBreak._time_text(14 * 60 + 2), "14:02", "klok")


func test_demo_loopt() -> void:
	_load_demo(true)
	check(await _reach_stage(TreatBreak.Stage.CLOSED, 50.0), "demo eindigt")
	check_equal(_dead().size(), 5, "met iedereen op de grond")
