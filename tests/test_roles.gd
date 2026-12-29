extends TestCase
## A role is only a data file: a new one needs no new code.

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
	spawner.extra_roles = [VISITOR]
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
	check(await until(func() -> bool: return routine.activity in errands, 60.0),
			"he goes on the outings from his data file")
	var watcher := Watcher.attach_to(visitor)
	check(watcher is Witness, "without a watcher in his role he is a witness")
	var fighter := Fighter.attach_to(visitor)
	check_equal(fighter.choose(), Fighter.Reaction.FREEZE, "he reacts with the odds from his role")
	visitor.health.take_damage(INF, &"test")
	check(visitor.health.is_dead, "he can die")
