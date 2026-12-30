extends TestCase
## A role is only a data file: a new one needs no new code.

const OFFICE_STAFF: StaffList = preload("res://office/office_staff.tres")
const FLOOR := preload("res://office/office_floor.tscn")
const VISITOR: StaffRole = preload("res://tests/roles/visitor.tres")


func _visitor() -> Person:
	var level: Node3D = FLOOR.instantiate()
	without_cutaway(level)
	level.set_script(null)
	stage.add_child(level)
	pocket_pencil(level.get_node("Player"))
	var spawner := StaffSpawner.new()
	spawner.staff_seed = 42
	spawner.autostart = false
	spawner.time_scale = 20.0
	spawner.staff = StaffLists.plus(OFFICE_STAFF, StaffLists.group_of(VISITOR, 1, true))
	level.add_child(spawner)
	for profile in spawner.spawn():
		if profile.role == VISITOR:
			return profile.person
	return null


func test_a_new_role_from_a_data_file_works_reacts_and_dies() -> void:
	var visitor := _visitor()
	check(visitor != null, "the spawner places someone with the new role")
	if visitor == null:
		return
	check(visitor.profile.title != "", "he gets a job title")
	check_equal(visitor.health.max_health, 50.0, "as strong as his data file says")
	var routine := Routine.of(visitor)
	check(routine != null, "he has a daily routine")
	var errands: Array[StringName] = [&"coffee", &"window"]
	var planned: Array[StringName] = []
	planned.assign(routine.rates.keys())
	check(planned.size() == errands.size() and errands.all(func(e: StringName) -> bool: return e in planned),
			"exactly the outings from his data file, none from the shared pile: %s" % [planned])
	check(await until(func() -> bool: return routine.activity in errands, 60.0),
			"he goes on the outings from his data file")
	var watcher := Watcher.attach_to(visitor)
	check(watcher is Witness, "without a watcher in his role he is a witness")
	var fighter := Fighter.attach_to(visitor)
	check_equal(fighter.choose(), Fighter.Reaction.FREEZE, "he reacts with the odds from his role")
	visitor.health.take_damage(INF, &"test")
	check(visitor.health.is_dead, "he can die")


func _odds_of(role: StaffRole, personality: StaffProfile.Personality) -> Array[float]:
	var person: Person = preload("res://people/person.tscn").instantiate()
	person.profile = StaffProfile.new()
	person.profile.role = role
	person.profile.personality = personality
	stage.add_child(person)
	var fighter := Fighter.attach_to(person)
	fighter.nerve = 1.0
	return fighter._odds()


func test_role_gives_base_odds_and_personality_shifts_them() -> void:
	var none := StaffProfile.Personality.NONE
	var panicker := StaffProfile.Personality.PANICKER
	check_equal(_odds_of(Roles.EMPLOYEE, none), Fighter.USUAL, "an employee without personality has the usual odds")
	check_equal(_odds_of(Roles.EMPLOYEE, panicker), Fighter.ODDS[panicker] as Array[float], "an employee has his personality's odds, as before")
	var handyman := _odds_of(Roles.HANDYMAN, none)
	check_equal(handyman, Roles.HANDYMAN.fight_odds, "a handyman without personality has his role's odds")
	var scared := _odds_of(Roles.HANDYMAN, panicker)
	check(scared[Fighter.Reaction.FLEE] > handyman[Fighter.Reaction.FLEE], "a panicking handyman flees more often")
	check_equal(scared[Fighter.Reaction.HIT], 0.0, "and like every panicker he never hits")
