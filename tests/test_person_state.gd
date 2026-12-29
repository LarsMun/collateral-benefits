extends TestCase
## One state per person (Person.State), with a signal on every change.
## What he knows (saw the player) stays apart from it.

const PERSON := preload("res://people/person.tscn")
const CONSULTANT := preload("res://player/consultant.tscn")

var _player: Consultant
var _sabotage: Sabotage
var _cleared: int = 0


func _ready() -> void:
	PeopleEvents.alarm_cleared.connect(func() -> void: _cleared += 1)


# --- Helpers ---

func _setup(player_at: Vector3) -> void:
	_cleared = 0
	add_floor(80.0)
	var region := NavigationRegion3D.new()
	var routes := NavigationMesh.new()
	routes.vertices = PackedVector3Array([Vector3(-39, 0.5, -39), Vector3(39, 0.5, -39),
			Vector3(39, 0.5, 39), Vector3(-39, 0.5, 39)])
	routes.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = routes
	stage.add_child(region)
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(), false)
	_player = CONSULTANT.instantiate()
	_player.position = player_at
	stage.add_child(_player)
	_player.set_physics_process(false)
	_sabotage = Sabotage.new()
	stage.add_child(_sabotage)
	await steps(3)


## Someone looking at the player, with senses and a fighter.
func _person(at: Vector3, job := StaffProfile.Job.EMPLOYEE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	var offset := _player.position - at
	person.rotation.y = atan2(-offset.x, -offset.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	stage.add_child(person)
	Watcher.attach_to(person)
	Fighter.attach_to(person)
	return person


## Every state the person passes through, in order.
func _record(person: Person) -> Array[Person.State]:
	var states: Array[Person.State] = []
	person.state_changed.connect(func(state: Person.State) -> void: states.append(state))
	return states


func _sabotage_for(seconds: float) -> void:
	Events.sabotage_started.emit(_sabotage, _player)
	await steps(roundi(seconds * 60.0))
	Events.sabotage_stopped.emit(_sabotage, _player)


func _is(person: Person, state: Person.State) -> Callable:
	return func() -> bool: return person.state == state


# --- Tests ---

func test_starts_calm() -> void:
	await _setup(Vector3(0, 0, -4))
	var person := _person(Vector3.ZERO)
	await steps(5)
	check_equal(person.state, Person.State.CALM, "nothing happened")


func test_strongest_feeling_counts_and_each_system_lets_go_alone() -> void:
	await _setup(Vector3(0, 0, -20))
	var person: Person = PERSON.instantiate()
	stage.add_child(person)
	var states := _record(person)
	var a := RefCounted.new()
	var b := RefCounted.new()
	person.feel(a, Person.State.ALARMED)
	person.feel(b, Person.State.FIGHTING)
	check_equal(person.state, Person.State.FIGHTING, "fighting goes over alarmed")
	person.calm_down(b)
	check_equal(person.state, Person.State.ALARMED, "the other one still alarms him")
	person.calm_down(a)
	check_equal(person.state, Person.State.CALM, "nobody makes him feel anything")
	check_equal(states, [Person.State.ALARMED, Person.State.FIGHTING, Person.State.ALARMED,
			Person.State.CALM] as Array[Person.State], "a signal on every change, and only then")


func test_suspicion_makes_uneasy_and_fades() -> void:
	await _setup(Vector3(0, 0, -4))
	var person := _person(Vector3.ZERO)
	await steps(5)
	await _sabotage_for(0.1)
	check_equal(person.state, Person.State.UNEASY, "something is off")
	check(await until(_is(person, Person.State.CALM), 3.0), "and he forgets it")


func test_witness_is_alarmed_and_reassured() -> void:
	await _setup(Vector3(0, 0, -1.2))
	var person := _person(Vector3.ZERO)
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(person.state, Person.State.ALARMED, "he saw it")
	check((Watcher.of(person) as Witness).calm(_player), "the excuse works")
	check_equal(person.state, Person.State.CALM, "reassured")


func test_alarm_that_stops() -> void:
	await _setup(Vector3(0, 0, -4))
	var person := _person(Vector3.ZERO)
	await steps(5)
	await _sabotage_for(1.0)
	check_equal(person.state, Person.State.ALARMED, "he saw it")
	# No guard and no security room: he reports on the spot, nobody hears it.
	check(await until(func() -> bool: return _cleared > 0, 8.0), "the alarm stops")
	check_equal(person.state, Person.State.CALM, "and he is calm again")
	check(Watcher.of(person).saw_player, "but still knows he saw the player")


func test_seen_attack_makes_fighting_and_guard_on_duty_too() -> void:
	await _setup(Vector3.ZERO)
	var person := _person(Vector3(0, 0, 4))
	var guard := _person(Vector3(3, 0, 4), StaffProfile.Job.GUARD)
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check_equal(person.state, Person.State.FIGHTING, "the colleague reacts to violence")
	check_equal(guard.state, Person.State.FIGHTING, "the guard is on duty")


func test_knocked_out_during_a_fight_and_waking_up() -> void:
	await _setup(Vector3.ZERO)
	var person := _person(Vector3(0, 0, 4))
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check_equal(person.state, Person.State.FIGHTING, "fighting")
	var states := _record(person)
	check(person.knock_out(2.0), "knocked out")
	check_equal(person.state, Person.State.UNCONSCIOUS, "unconscious goes over fighting")
	check(not Fighter.of(person).is_active(), "the fighter reads it and stops")
	check(await until(func() -> bool: return not person.is_unconscious(), 4.0), "comes round")
	check(person.state != Person.State.UNCONSCIOUS, "awake again")
	check_equal(person.state == Person.State.FIGHTING, Fighter.of(person).is_active(),
			"state and fighter agree")
	check(states.has(Person.State.UNCONSCIOUS), "the change was signalled")


func test_unconscious_witness_stays_a_witness() -> void:
	await _setup(Vector3(0, 0, -4))
	var person := _person(Vector3.ZERO)
	await steps(5)
	await _sabotage_for(1.0)
	check(Watcher.of(person).saw_player, "he saw the player")
	check(person.knock_out(1.0), "knocked out")
	check_equal(person.state, Person.State.UNCONSCIOUS, "unconscious")
	check(Watcher.of(person).saw_player, "knowing is no state: still a witness")
	person.wake()
	check(person.state != Person.State.UNCONSCIOUS, "awake")
	check(Watcher.of(person).saw_player, "and still a witness")


func test_dead_is_dead() -> void:
	await _setup(Vector3(0, 0, -20))
	var person := _person(Vector3.ZERO)
	await steps(3)
	var states := _record(person)
	person.health.take_damage(INF, &"test")
	check_equal(person.state, Person.State.DEAD, "dead")
	person.feel(self, Person.State.FIGHTING)
	check_equal(person.state, Person.State.DEAD, "nothing changes that")
	person.calm_down(self)
	check_equal(states, [Person.State.DEAD] as Array[Person.State], "signalled once")
