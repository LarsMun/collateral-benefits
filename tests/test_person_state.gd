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


func test_witness_goes_from_uneasy_to_alarmed_and_is_reassured() -> void:
	await _setup(Vector3(0, 0, -1.2))
	var person := _person(Vector3.ZERO)
	await steps(5)
	var states := _record(person)
	await _sabotage_for(1.0)
	check_equal(person.state, Person.State.ALARMED, "he saw it")
	check(states.find(Person.State.UNEASY) != -1 and states.find(Person.State.UNEASY) < states.find(Person.State.ALARMED),
			"first uneasy, then alarmed")
	check((Watcher.of(person) as Witness).calm(_player), "the excuse works")
	check_equal(person.state, Person.State.ALARMED, "still listening to the excuse")
	check(await until(_is(person, Person.State.CALM), Witness.CALM_TIME + 1.0), "reassured")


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
	check_equal(guard.state, Person.State.HUNTING, "the guard is on duty")


func test_fighter_leaves_an_alarmed_colleague_alone() -> void:
	await _setup(Vector3.ZERO)
	var person := _person(Vector3(0, 0, 4))
	var other := _person(Vector3(3, 0, 4))
	await steps(3)
	var fighter := Fighter.of(person)
	check(fighter._should_warn(), "nobody is on the way to security yet")
	var alarm := RefCounted.new()
	other.feel(alarm, Person.State.ALARMED)
	check(not fighter._should_warn(), "an alarmed witness already warns security")
	other.calm_down(alarm)
	person.feel(alarm, Person.State.ALARMED)
	check(not fighter.see_attack(_player), "busy raising the alarm, he does not react to the attack")
	check_equal(fighter.state, Fighter.State.CALM, "and his fighter stays calm")
	fighter._flee()
	check_equal(fighter.state, Fighter.State.KEEP_AWAY, "already alarmed: he keeps away instead of running to security")
	check((Watcher.of(person) as Witness).state != Witness.State.RUNNING, "the witness was not sent running")
	person.calm_down(alarm)


func test_guard_calm_again_when_duty_ends() -> void:
	await _setup(Vector3.ZERO)
	var guard := _person(Vector3(0, 0, 4), StaffProfile.Job.GUARD)
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check_equal(guard.state, Person.State.HUNTING, "on duty")
	(Watcher.of(guard) as GuardDuty)._abort()
	check_equal(guard.state, Person.State.CALM, "duty over, calm again")
	check(_cleared > 0, "and the alarm stops")


func test_panicker_frightened_by_an_accident_and_calm_at_shelter() -> void:
	await _setup(Vector3(0, 0, -20))
	var person := _person(Vector3.ZERO)
	person.profile.personality = StaffProfile.Personality.PANICKER
	var routine := Routine.new()
	routine.name = "Routine"
	person.add_child(routine)
	await steps(3)
	var accident := Accident.new()
	accident.position = Vector3(1, 0, 0)
	stage.add_child(accident)
	var victims: Array[Node3D] = []
	Events.accident_struck.emit(accident, victims)
	check_equal(person.state, Person.State.FRIGHTENED, "he runs for shelter")
	check(PersonActions.attach_to(person).knock_out.can_perform(), "fright gives way to the player")
	check(await until(_is(person, Person.State.CALM), 15.0), "calm once he is safe")


# --- Behaviour that must not change ---

## The player stands 80 degrees to the side: out of sight, but not behind him.
func _turn_away(person: Person, degrees: float) -> void:
	var offset := _player.global_position - person.global_position
	person.rotation.y = atan2(-offset.x, -offset.z) + deg_to_rad(degrees)


func test_stab_from_the_side_surprises_a_colleague_but_not_a_guard_on_duty() -> void:
	await _setup(Vector3.ZERO)
	var person := _person(Vector3(0, 0, 4))
	var guard := _person(Vector3(3, 0, 4), StaffProfile.Job.GUARD)
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(Fighter.of(person).is_active(), "the colleague is shocked")
	_turn_away(person, 80.0)
	check(_player.fight._is_surprised(person), "shocked colleague: from the side is enough")
	Fighter.of(person).give_way()
	_turn_away(person, 80.0)
	check(_player.fight._is_surprised(person), "keeping away: from the side is enough")
	check(Watcher.of(guard).is_active(), "the guard is on duty")
	_turn_away(guard, 80.0)
	check(not _player.fight._is_surprised(guard), "a guard on duty looks sideways")
	_turn_away(guard, 150.0)
	check(_player.fight._is_surprised(guard), "but not behind him")


func test_guard_shows_the_alarm_sign_only_when_hunting() -> void:
	await _setup(Vector3(0, 0, -30))
	var guard := _person(Vector3.ZERO, StaffProfile.Job.GUARD)
	guard.rotation.y = PI
	await steps(3)
	var duty := Watcher.of(guard) as GuardDuty
	duty.seen_at = Vector3(0, 0, 6)
	duty._on_blood_found()
	await steps(2)
	check_equal(duty.state, GuardDuty.State.GO_LOOK, "he goes to look")
	check(not duty.mark.alert, "going to look: no alarm sign")
	duty._abort()
	_player.global_position = Vector3(0, 0, -3)
	guard.rotation.y = 0.0
	await steps(2)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	await steps(2)
	check_equal(duty.state, GuardDuty.State.CHASE, "he hunts")
	check(duty.mark.alert, "hunting: the alarm sign")


func test_knock_out_allowed_and_refused_as_before() -> void:
	await _setup(Vector3.ZERO)
	var free := _person(Vector3(-3, 0, 4))
	var person := _person(Vector3(0, 0, 4))
	var guard := _person(Vector3(3, 0, 4), StaffProfile.Job.GUARD)
	var victim := _person(Vector3(6, 0, 4))
	for someone: Person in [free, person, guard, victim]:
		PersonActions.attach_to(someone)
	await steps(3)
	victim.take_control(self, Person.ACCIDENT_PRIORITY)
	check(not PersonActions.of(victim).knock_out.can_perform(), "an accident has him: refused")
	check(PersonActions.of(free).knock_out.can_perform(), "nobody has him: allowed")
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(person.controller is Fighter, "the colleague reacts")
	check(not PersonActions.of(person).knock_out.can_perform(), "a reacting colleague: refused")
	check(not PersonActions.of(guard).knock_out.can_perform(), "a guard on duty: refused")
	victim.release_control(self)


func test_knock_out_allowed_on_a_running_witness() -> void:
	await _setup(Vector3(0, 0, -1.2))
	var person := _person(Vector3.ZERO)
	PersonActions.attach_to(person)
	await steps(5)
	await _sabotage_for(1.0)
	check(person.controller is Witness, "the witness has him")
	check(PersonActions.of(person).knock_out.can_perform(), "fright gives way to the player")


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
	check(person.state < Person.State.HUNTING, "awake again, and the fight he was knocked out of is over")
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
