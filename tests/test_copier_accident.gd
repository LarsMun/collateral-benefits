extends TestCase
## Kopieerapparaat met overbrugde invoer.

const PERSON := preload("res://people/person.tscn")
const COPIER := preload("res://office/furniture/copier.tscn")
const ACCIDENT := preload("res://office/accidents/copier/copier_accident.tscn")
const SPILL := preload("res://core/spill.tscn")
const LEVEL := preload("res://office/play_office.tscn")

var _copier: Node3D
var _accident: CopierAccident
var _sabotage: Sabotage
var _spot: Spot
var _person: Person


func _setup(near_misses: int = 1) -> void:
	add_floor()
	_copier = COPIER.instantiate()
	_spot = Spot.new()
	_spot.kind = Spot.Kind.COPIER
	_spot.position = Vector3(0.1, 0, 1.35)
	stage.add_child(_spot)
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_accident.buildup_time = 0.5
	_accident.settle_time = 0.2
	_copier.add_child(_accident)
	stage.add_child(_copier)
	_sabotage = _accident.get_node("Sabotage")
	_person = _add_person(_spot.position)


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func _copy() -> void:
	_spot.claim(_person)
	_person.act(CharacterLook.Action.INTERACT)


func _until_dead(person: Person, seconds: float) -> bool:
	return await until(func() -> bool: return person.health.is_dead, seconds)


func _rig(person: Person) -> Node3D:
	return person.look.get_node("Rig")


func test_zonder_sabotage_gebeurt_er_niets() -> void:
	_setup(0)
	_copy()
	await steps(180)
	check(not _person.health.is_dead, "kopiëren is veilig")
	check_equal(_accident.phase, Accident.Phase.IDLE, "niet op scherp")
	check_equal(_accident.machine.hunger, 0.0, "geen trek")
	_person.slip()
	await steps(60)
	check(not _person.health.is_dead, "uitglijden bij een gewoon apparaat is onschuldig")


func test_eerst_bijna_dan_raak_en_wie_wacht_blijft_leven() -> void:
	_setup()
	var waiting := _add_person(_spot.position + Vector3(1.0, 0, 0.2))
	_sabotage.perform(waiting)
	await steps(60)
	check(not waiting.health.is_dead and _accident.phase == Accident.Phase.ARMED, "wachten is geen kopiëren")
	_copy()
	check(await until(func() -> bool: return _person.controller == _accident, 4.0), "bijna-moment")
	check(not _person.health.is_dead, "de eerste keer rukt hij zich los")
	check_equal(_person.look.get_node("Rig/AnimationPlayer").current_animation, "copier/tug", "hij zit vast")
	check(await until(func() -> bool: return _person.controller == null, 5.0), "daarna mag hij weer verder")
	check(_person.look.position.is_zero_approx(), "hij staat weer op zijn plek")
	check(_spot.is_free(), "de plek is weer vrij")
	_copy()
	check(await _until_dead(_person, 4.0), "de tweede keer is raak")
	check_equal(_person.health.last_cause, &"copier", "oorzaak")
	await steps(520)
	check(not waiting.health.is_dead, "wie ernaast wacht, leeft nog")
	check_equal(_accident.output.copies_out, 20, "twintig kopieën")
	check(_accident.output.has_node("Original"), "het origineel hangt eruit")
	# Er is geen lichaam meer, maar de persoon bestaat nog, bij de stapel.
	check(is_instance_valid(_person) and _person.is_inside_tree(), "persoon blijft bestaan")
	check(not _rig(_person).visible, "lichaam is weg")
	check(_person.global_position.distance_to(_copier.to_global(CopierOutput.STACK)) < 0.05, "hij ligt op de stapel")
	check(_copier.is_in_group("broken"), "apparaat is kapot")
	check(not _spot.is_in_group("spots"), "plek is buiten gebruik")
	check(not _sabotage.can_perform(), "kan niet nog een keer")


func test_wie_op_tijd_wegloopt_overleeft() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	_person.walk_to(Vector3(4, 0, 4))
	_spot.release(_person)
	await steps(90)
	check(not _person.health.is_dead, "op tijd weg")
	check_equal(_accident.phase, Accident.Phase.ARMED, "blijft op scherp")
	check_equal(_accident.machine.hunger, 0.0, "apparaat komt tot rust")


func test_uitglijder_gaat_er_meteen_in() -> void:
	_setup(5)
	_spot.claim(_person)
	_sabotage.perform(_person)
	var slider := _add_person(Vector3(1.0, 0, 3.4))
	await steps(5)
	slider.look_at(Vector3(0.6, 0, 0))
	check(not slider.health.is_dead, "op afstand is er niets aan de hand")
	slider.slip()
	check(await _until_dead(slider, 1.0), "uitglijder is meteen raak")
	check_equal(slider.health.last_cause, &"copier", "oorzaak")
	check(not _person.health.is_dead, "wie stond te kopiëren, laat alleen los")
	check(_spot.occupant == null and _person.controller == null, "en is weer vrij")
	await steps(300)
	check(not _rig(slider).visible, "uitglijder is ingevoerd")


func test_plas_bij_het_apparaat_staat_tijdens_de_klap_onder_stroom() -> void:
	_setup(0)
	var spill: Spill = SPILL.instantiate()
	spill.radius = 0.6
	spill.position = Vector3(1.9, 0, 0.8)
	stage.add_child(spill)
	var wet := _add_person(spill.position)
	var dry := _add_person(Vector3(-3.0, 0, 1.6))
	_sabotage.perform(dry)
	await steps(10)
	check(not spill.has_trait(Traits.Type.POWERED), "vooraf is de plas veilig")
	_copy()
	check(await _until_dead(_person, 4.0), "kopiist geraakt")
	await steps(8)
	check(wet.health.is_dead, "wie in de plas staat ook")
	check_equal(wet.health.last_cause, Spill.CAUSE, "via de plas")
	check(not dry.health.is_dead, "wie droog staat niet")
	await steps(200)
	check(not spill.has_trait(Traits.Type.POWERED), "daarna is de stroom eraf")
	check_equal(_person.health.last_cause, &"copier", "het apparaat was hem voor")


func test_herstellen_maakt_het_onschadelijk() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	var bypass: Node3D = _accident.get_node("Machine/Bypass")
	check(bypass.visible, "overbrugging is te zien")
	_sabotage.restore()
	await steps(120)
	check(not _person.health.is_dead, "op tijd hersteld")
	check_equal(_accident.phase, Accident.Phase.IDLE, "niet meer op scherp")
	check(not bypass.visible, "overbrugging is weg")
	check(absf(_accident.machine.lid - CopierMachine.LID_REST) < 0.5, "klep staat weer gewoon")
	check(_sabotage.can_perform(), "kan opnieuw")


func test_schrik_tijdens_het_bijna_moment_laat_hem_los() -> void:
	_setup()
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _person.controller == _accident, 4.0), "bijna-moment")
	await steps(20)
	check(_person.take_control(self, 20), "schrik gaat voor")
	await steps(5)
	check(_person.look.position.is_zero_approx(), "uiterlijk staat weer recht")
	check(not _accident.get_node("Strap").visible, "niets zit meer vast")
	check(_person.controller == self, "ongeval pakt hem niet terug")


## In het echte level: dagritme, getuigen, bereik van het potlood, camera.
func test_op_de_verdieping_gebeurt_het_vanzelf_en_gaat_de_dag_door() -> void:
	var level: Node3D = LEVEL.instantiate()
	level.get_node("Round").set("with_furniture_accidents", false)
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 12, 10.0)
	_copier = level.find_child("Copier", true, false)
	_accident = _copier.get_node_or_null("CopierAccident")
	if _accident == null:
		_accident = ACCIDENT.instantiate()
		_copier.add_child(_accident)
	_sabotage = _accident.get_node("Sabotage")

	# De speler kan erbij, opzij van het apparaat en niet op de kopieerplek.
	var player: Consultant = get_tree().get_first_node_in_group("player")
	var map := level.get_world_3d().navigation_map
	await until(func() -> bool: return NavigationServer3D.map_get_closest_point(map, _copier.global_position) != Vector3.ZERO, 5.0)
	var beside := NavigationServer3D.map_get_closest_point(map, _copier.to_global(Vector3(-1.9, 0, 0.4)))
	check(Reach.flat_distance(beside, _sabotage.global_position) < 1.2, "speler kan ernaast staan (%s)" % _copier.to_local(beside))
	var home := player.global_position
	player.global_position = Vector3(beside.x, home.y, beside.z)
	await steps(3)
	check((player.get_node("Pencil") as Pencil)._can_reach(_sabotage), "potlood kan erbij")
	player.global_position = home
	await steps(3)

	_sabotage.perform(player)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 300.0), "binnen vijf minuten raak")
	var dead: Array = get_tree().get_nodes_in_group("staff").filter(
			func(person: Person) -> bool: return person.health.is_dead)
	check_equal(dead.size(), 1, "één slachtoffer")
	await steps(600)
	check(Spot.of_kind(get_tree(), Spot.Kind.COPIER).is_empty(), "geen kopieerplek meer")

	# Drie minuten verder: iedereen doet nog dingen en niemand gaat kopiëren.
	var seen: Dictionary[Person, Dictionary] = {}
	for i in 180:
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.health.is_dead:
				continue
			var activity := Routine.of(person).activity
			check(activity != &"copier", "%s gaat nog kopiëren" % person.display_name)
			seen.get_or_add(person, {})[activity] = true
		await steps(60)
	check_equal(seen.size(), 11, "de rest leeft")
	for person in seen:
		check(seen[person].size() >= 2, "%s staat stil bij %s" % [person.display_name, seen[person].keys()])


func test_meldingen() -> void:
	check(CopierAccident.REPORTS.size() >= 5, "genoeg teksten")
	for text in CopierAccident.REPORTS:
		check(text.contains("{naam}"), "noemt de naam: " + text)
		check(not text.format({"naam": "J. Bakker"}).contains("{"), "plekhouder ingevuld: " + text)


func test_demo_eindigt_raak() -> void:
	var demo: Node = load("res://office/accidents/copier/copier_demo.tscn").instantiate()
	stage.add_child(demo)
	var accident: CopierAccident = demo.get_node("Room/Furniture/Copier/CopierAccident")
	check(await until(func() -> bool: return accident.phase == Accident.Phase.DONE, 30.0), "demo eindigt raak")
