extends TestCase
## De puzzel van het raam in het echte level: schroevendraaier, sponning, en
## iemand die het te warm krijgt.

const LEVEL := preload("res://office/play_office.tscn")

var _level: Node3D
var _player: Consultant
var _heating: Heating
var _accident: WindowAccident
var _sabotage: Sabotage
var _plan: AccidentPlan


func _start() -> void:
	_level = LEVEL.instantiate()
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	await until(func() -> bool: return _level.has_node("PatchPanel"), 10.0)
	await steps(10)
	_player = get_tree().get_first_node_in_group("player")
	_heating = _level.get_node(Heating.SHELL).get_node("Heating")
	_accident = _level.get_node(Heating.SHELL).get_node("LooseWindow/WindowAccident")
	_sabotage = _accident.get_node("Sabotage")
	for plan: AccidentPlan in get_tree().get_nodes_in_group("accident_plan"):
		if plan.cause == &"window":
			_plan = plan


## Een knop waar nu iemand zit.
func _occupied_knob() -> RadiatorKnob:
	for knob in _heating.knobs:
		if knob._sitter() != null:
			return knob
	return null


## Draait een bezette knop open en wacht tot er iemand zit te puffen.
func _warm_someone() -> RadiatorKnob:
	check(await until(func() -> bool: return _occupied_knob() != null, 60.0), "er zit iemand achter een bureau")
	var knob := _occupied_knob()
	check(knob.perform(_player), "knop open")
	check(await until(func() -> bool: return is_instance_valid(knob.guest), 20.0), "iemand krijgt het warm")
	return knob


func _fans(person: Person) -> int:
	return person.look._skeleton.get_children().filter(func(node: Node) -> bool: return node is Fanning).size()


func test_elke_kolom_heeft_een_knop() -> void:
	await _start()
	check_equal(_heating.knobs.size(), 5, "vijf kolommen")
	for knob in _heating.knobs:
		check_equal(knob.desks.size(), 2, "%s: twee bureaus" % knob.name)
		check(knob.is_innocent(), "geen sabotage")
		# Vanaf ergens langs de ramen wint deze knop de prompt, en niets anders.
		var wins := false
		for x: float in [-0.5, 0.0, 0.5]:
			_player.global_position = _player_place(knob.global_position + Vector3(x, 0, 0.6))
			await steps(3)
			wins = wins or _player.pencil._nearest_sabotage() == knob
		check(wins, "%s is te bedienen" % knob.name)


func _player_place(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.05, at.z)


func test_de_prompt_van_het_raam_blijft_van_het_raam() -> void:
	await _start()
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await steps(3)
	check_equal(_player.pencil._nearest_sabotage(), _sabotage, "het raam wint")


func test_vast_raam_dan_waait_hij_alleen_uit() -> void:
	await _start()
	var aired: Array[Person] = []
	_heating.aired.connect(func(person: Person) -> void: aired.append(person))
	check(await until(func() -> bool: return _occupied_knob() != null, 60.0), "er zit iemand")
	_player.global_position = _player_place(_occupied_knob().global_position + Vector3(0, 0, 0.65))
	await steps(3)
	var knob := await _warm_someone()
	var trip := knob.guest
	var trip_id := trip.get_instance_id()
	var person := trip.person
	check(person.is_seated, "hij puft op zijn stoel")
	check_equal(_fans(person), 1, "en wappert")
	check(not knob.can_perform(), "staat al open")
	check(get_tree().get_nodes_in_group("watchers").all(func(watcher: Watcher) -> bool: return not watcher.saw_player), "niemand is getuige")
	check(await until(func() -> bool: return not aired.is_empty(), 90.0), "komt bij het raam")
	check_equal(aired[0] if not aired.is_empty() else null, person, "de goede persoon")
	check(not knob.is_open(), "de knop is vanzelf gezakt")
	check(knob.can_perform(), "en kan opnieuw")
	check(await until(func() -> bool: return not is_instance_id_valid(trip_id), 20.0), "en gaat weer")
	check(not person.health.is_dead, "leeft nog")
	check_equal(_fans(person), 0, "papier is weg")
	check(await until(func() -> bool: return person.controller == Routine.of(person), 5.0), "dagritme loopt weer")
	check(_plan.step(WindowPlan.AIR).is_done, "de stap telt, ook met een vast raam")
	check(not _plan.is_complete(), "het plan is nog niet rond")


func test_een_tweede_knop_zet_de_eerste_dicht() -> void:
	await _start()
	var knob := await _warm_someone()
	var person := knob.guest.person
	var other: RadiatorKnob = _heating.knobs[(_heating.knobs.find(knob) + 1) % 5]
	check(other.perform(_player), "tweede knop")
	check(not knob.is_open() and other.is_open(), "één tegelijk")
	await steps(3)
	check(person.is_seated and not person.controller is FreshAir, "de eerste knapt op en blijft zitten")


func test_zonder_bezoek_zakt_de_knop() -> void:
	await _start()
	var knob := _heating.knobs[0]
	knob.desks.clear()
	knob.perform(_player)
	check(await until(func() -> bool: return not knob.is_open(), RadiatorKnob.OPEN_TIME + 2.0), "vanzelf dicht")
	check(knob.can_perform(), "en weer te gebruiken")


func test_weggeroepen_of_dood_ruimt_op() -> void:
	await _start()
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	person.take_control(self, 20)
	await steps(120)
	check(not is_instance_valid(trip), "schrik breekt het af")
	check_equal(_fans(person), 0, "zonder papier")
	person.release_control(self)
	knob.cool()
	var second := await _warm_someone()
	trip = second.guest
	person = trip.person
	check(await until(func() -> bool: return trip.stage == FreshAir.Stage.WALKING, 60.0), "onderweg")
	var spot := trip._spot
	check_equal(spot.occupant, person, "de plek is voor hem")
	person.health.take_damage(INF, &"other")
	await steps(5)
	check(spot.is_free() and not is_instance_valid(trip), "plek weer vrij")


func test_brandalarm_gaat_voor() -> void:
	await _start()
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	var alarm := Gathering.new()
	alarm.priority = 7
	stage.add_child(alarm)
	alarm.call_person(person, Vector3(0, 0, 4.5), Vector3.ZERO)
	check(await until(func() -> bool: return alarm.arrived_count() == 1, 60.0), "hij gaat naar de verzamelplaats")
	check(not is_instance_valid(trip), "en vergeet de warmte")
	check(person.walk_speed > 2.1, "op het tempo van het alarm")
	alarm.dismiss()
	check(await until(func() -> bool: return person.controller is Routine or person.controller is FreshAir, 10.0), "daarna verder")
	check(person.walk_speed < 2.2, "op zijn eigen tempo")


## Alles achter elkaar, met de echte toetsen voor pakken en losdraaien.
func test_de_hele_keten() -> void:
	await _start()
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var watcher := Watcher.of(person)
		if watcher != null:
			watcher.free() # betrapt worden is een andere test
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await _hold_interact(150)
	check(not _sabotage.is_done, "zonder schroevendraaier gebeurt er niets")
	var tool: ThrownItem = null
	for node in get_tree().get_nodes_in_group(ThrownItem.GROUP):
		if (node as ThrownItem).kind == ThrownItem.Kind.SCREWDRIVER:
			tool = node
	check(tool != null, "er ligt een schroevendraaier")
	if tool == null:
		return
	_player.fight.take_weapon(tool)
	_player.fight.toggle_hidden()
	await steps(20)
	check(_plan.step(WindowPlan.TOOL).is_done, "stap 1")
	# Eerst iemand warm stoken; dan is het raam van hem en komt er niemand tussen.
	check(await until(func() -> bool: return _heating.fresh_air_spot().is_free(), 60.0), "niemand bij het raam")
	var knob := await _warm_someone()
	var trip := knob.guest
	var person := trip.person
	trip._left = 60.0
	check(await until(func() -> bool: return trip._spot != null and _sabotage.can_be_done_by(_player), 50.0), "hij wil naar het raam")
	_player.global_position = _player_place(_sabotage.global_position + Vector3(0, 0, 0.7))
	await _hold_interact(150)
	check(_sabotage.is_done, "losgedraaid terwijl hij puft")
	await steps(20)
	check(_plan.step(WindowPlan.FRAME).is_done, "stap 2")
	_player.global_position = Vector3(0, 0.05, 2.4)
	trip._left = 0.0
	check(await until(func() -> bool: return _plan.is_complete(), 90.0), "stap 3, plan compleet")
	check(await until(func() -> bool: return person.health.is_dead, 30.0), "en hij valt")
	check_equal(person.health.last_cause, &"window", "door het raam")
	await steps(5)
	check(not knob.can_perform(), "zonder raam is er niets meer te halen")
	check(get_tree().get_nodes_in_group("spots").all(func(spot: Spot) -> bool: return spot.occupant != person), "geen plek bezet")
	await steps(900)
	for other: Person in get_tree().get_nodes_in_group("staff"):
		check(not other.controller is FreshAir, "niemand gaat er nog heen")


func _hold_interact(count: int) -> void:
	await steps(3)
	Input.action_press("interact")
	await steps(count)
	Input.action_release("interact")
	await steps(3)
