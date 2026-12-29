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


func test_first_near_miss_then_hit() -> void:
	var made := _setup(1)
	var accident: Accident = made[0]
	var person: Person = made[1]
	accident.trigger(person)
	await steps(20)
	check_equal(accident.phase, Accident.Phase.IDLE, "without sabotage nothing happens")
	accident.arm()
	accident.trigger(person)
	await steps(20)
	check(not person.health.is_dead, "first time it just goes well")
	accident.trigger(person)
	await steps(20)
	check(person.health.is_dead, "second time is a hit")
	check_equal(person.health.last_cause, &"test", "oorzaak")
	var expected: Array[Accident.Phase] = [Accident.Phase.ARMED, Accident.Phase.BUILDUP,
			Accident.Phase.NEAR_MISS, Accident.Phase.ARMED, Accident.Phase.BUILDUP,
			Accident.Phase.STRIKE, Accident.Phase.DONE]
	check_equal(_phases, expected, "order of the build-up")


func test_disarm_during_the_run_up() -> void:
	var made := _setup(0)
	made[0].arm()
	made[0].trigger(made[1])
	await steps(4)
	made[0].disarm()
	await steps(20)
	check(not made[1].health.is_dead, "restored in time, so nobody hit")


func test_sabotage_arms_and_can_be_restored() -> void:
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
	check(sabotage.perform(made[1]), "sabotage works")
	check(not sabotage.perform(made[1]), "twice is not possible")
	Events.sabotage_performed.disconnect(listener)
	check_equal(seen.size(), 1, "witnesses get one notice")
	check(thing.has_trait(Traits.Type.LOOSE), "object is loose")
	check_equal(made[0].phase, Accident.Phase.ARMED, "accident is armed")
	sabotage.restore()
	check(not thing.has_trait(Traits.Type.LOOSE), "object is fixed again")
	check_equal(made[0].phase, Accident.Phase.IDLE, "ongeval is onschadelijk")
