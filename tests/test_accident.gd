extends TestCase

const PERSON := preload("res://people/person.tscn")

var _phases: Array[Accident.Phase] = []


func _setup(near_misses: int) -> Array:
	add_floor()
	_phases.clear()
	var accident := Accident.new()
	accident.near_misses = near_misses
	accident.buildup_time = 0.2
	accident.cause = &"test"
	stage.add_child(accident)
	var person: Person = PERSON.instantiate()
	stage.add_child(person)
	if not Events.accident_phase_changed.is_connected(_on_phase):
		Events.accident_phase_changed.connect(_on_phase)
	return [accident, person]


func _on_phase(_accident: Accident, phase: Accident.Phase) -> void:
	_phases.append(phase)


func test_eerst_bijna_dan_raak() -> void:
	var made := _setup(1)
	var accident: Accident = made[0]
	var person: Person = made[1]
	accident.trigger(person)
	await steps(20)
	check_equal(accident.phase, Accident.Phase.IDLE, "zonder sabotage gebeurt er niets")
	accident.arm()
	accident.trigger(person)
	await steps(20)
	check(not person.health.is_dead, "eerste keer gaat het net goed")
	accident.trigger(person)
	await steps(20)
	check(person.health.is_dead, "tweede keer is raak")
	check_equal(person.health.last_cause, &"test", "oorzaak")
	var expected: Array[Accident.Phase] = [Accident.Phase.ARMED, Accident.Phase.BUILDUP,
			Accident.Phase.NEAR_MISS, Accident.Phase.ARMED, Accident.Phase.BUILDUP,
			Accident.Phase.STRIKE, Accident.Phase.DONE]
	check_equal(_phases, expected, "volgorde van de opbouw")


func test_onschadelijk_maken_tijdens_de_aanloop() -> void:
	var made := _setup(0)
	made[0].arm()
	made[0].trigger(made[1])
	await steps(4)
	made[0].disarm()
	await steps(20)
	check(not made[1].health.is_dead, "op tijd hersteld, dus niemand geraakt")


func test_sabotage_zet_op_scherp_en_is_te_herstellen() -> void:
	var made := _setup(0)
	var thing := Reactive.new()
	stage.add_child(thing)
	var sabotage := Sabotage.new()
	sabotage.accident = made[0]
	sabotage.target = thing
	sabotage.adds = [Traits.Type.LOOSE]
	stage.add_child(sabotage)
	var seen: Array[Node3D] = []
	var listener := func(_what: Sabotage, actor: Node3D) -> void: seen.append(actor)
	Events.sabotage_performed.connect(listener)
	check(sabotage.perform(made[1]), "sabotage lukt")
	check(not sabotage.perform(made[1]), "twee keer kan niet")
	Events.sabotage_performed.disconnect(listener)
	check_equal(seen.size(), 1, "getuigen krijgen één melding")
	check(thing.has_trait(Traits.Type.LOOSE), "voorwerp zit los")
	check_equal(made[0].phase, Accident.Phase.ARMED, "ongeval staat op scherp")
	sabotage.restore()
	check(not thing.has_trait(Traits.Type.LOOSE), "voorwerp zit weer vast")
	check_equal(made[0].phase, Accident.Phase.IDLE, "ongeval is onschadelijk")
