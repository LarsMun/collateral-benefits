extends TestCase
## Copier with bypassed feed.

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


func test_without_sabotage_nothing_happens() -> void:
	_setup(0)
	_copy()
	await steps(180)
	check(not _person.health.is_dead, "copying is safe")
	check_equal(_accident.phase, Accident.Phase.IDLE, "not armed")
	check_equal(_accident.machine.hunger, 0.0, "no pull")
	_person.slip()
	await steps(60)
	check(not _person.health.is_dead, "slipping at an ordinary machine is harmless")


func test_first_close_call_then_hit_and_who_waits_lives() -> void:
	_setup()
	var waiting := _add_person(_spot.position + Vector3(1.0, 0, 0.2))
	_sabotage.perform(waiting)
	await steps(60)
	check(not waiting.health.is_dead and _accident.phase == Accident.Phase.ARMED, "waiting is not copying")
	_copy()
	check(await until(func() -> bool: return _person.controller == _accident, 4.0), "close call")
	check(not _person.health.is_dead, "the first time he tears himself loose")
	check_equal(_person.look.get_node("Rig/AnimationPlayer").current_animation, "copier/tug", "he is stuck")
	check(await until(func() -> bool: return _person.controller == null, 5.0), "then he may carry on")
	check(_person.look.position.is_zero_approx(), "he stands in his place again")
	check(_spot.is_free(), "the spot is free again")
	_copy()
	check(await _until_dead(_person, 4.0), "the second time is a hit")
	check_equal(_person.health.last_cause, &"copier", "oorzaak")
	await steps(520)
	check(not waiting.health.is_dead, "whoever waits beside it is still alive")
	check_equal(_accident.output.copies_out, 20, "twenty copies")
	check(_accident.output.has_node("Original"), "the original hangs out")
	# There is no body anymore, but the person still exists, at the stack.
	check(is_instance_valid(_person) and _person.is_inside_tree(), "person keeps existing")
	check(not _rig(_person).visible, "body is gone")
	check(_person.global_position.distance_to(_copier.to_global(CopierOutput.STACK)) < 0.05, "he lies on the stack")
	check(_copier.is_in_group("broken"), "apparaat is kapot")
	check(not _spot.is_in_group("spots"), "spot is out of use")
	check(not _sabotage.can_perform(), "cannot be done again")


func test_who_walks_away_in_time_survives() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	_person.walk_to(Vector3(4, 0, 4))
	_spot.release(_person)
	await steps(90)
	check(not _person.health.is_dead, "away in time")
	check_equal(_accident.phase, Accident.Phase.ARMED, "stays armed")
	check_equal(_accident.machine.hunger, 0.0, "machine comes to rest")


func test_slider_goes_straight_in() -> void:
	_setup(5)
	_spot.claim(_person)
	_sabotage.perform(_person)
	var slider := _add_person(Vector3(1.0, 0, 3.4))
	await steps(5)
	slider.look_at(Vector3(0.6, 0, 0))
	check(not slider.health.is_dead, "at a distance nothing is wrong")
	slider.slip()
	check(await _until_dead(slider, 1.0), "slider is hit at once")
	check_equal(slider.health.last_cause, &"copier", "oorzaak")
	check(not _person.health.is_dead, "whoever was copying only lets go")
	check(_spot.occupant == null and _person.controller == null, "and is free again")
	await steps(300)
	check(not _rig(slider).visible, "uitglijder is ingevoerd")


func test_puddle_by_the_machine_is_live_during_the_blow() -> void:
	_setup(0)
	var spill: Spill = SPILL.instantiate()
	spill.radius = 0.6
	spill.position = Vector3(1.9, 0, 0.8)
	stage.add_child(spill)
	var wet := _add_person(spill.position)
	var dry := _add_person(Vector3(-3.0, 0, 1.6))
	_sabotage.perform(dry)
	await steps(10)
	check(not spill.has_trait(Traits.Type.POWERED), "beforehand the puddle is safe")
	_copy()
	check(await _until_dead(_person, 4.0), "copier user hit")
	await steps(8)
	check(wet.health.is_dead, "whoever stands in the puddle too")
	check_equal(wet.health.last_cause, Spill.CAUSE, "via the puddle")
	check(not dry.health.is_dead, "whoever stands dry is not")
	await steps(200)
	check(not spill.has_trait(Traits.Type.POWERED), "afterwards the power is off")
	check_equal(_person.health.last_cause, &"copier", "the machine got him first")


func test_restoring_makes_it_harmless() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "aanloop")
	var bypass: Node3D = _accident.get_node("Machine/Bypass")
	check(bypass.visible, "bypass is visible")
	_sabotage.restore()
	await steps(120)
	check(not _person.health.is_dead, "restored in time")
	check_equal(_accident.phase, Accident.Phase.IDLE, "no longer armed")
	check(not bypass.visible, "bypass is gone")
	check(absf(_accident.machine.lid - CopierMachine.LID_REST) < 0.5, "lid is normal again")
	check(_sabotage.can_perform(), "can be done again")


func test_fright_during_the_close_call_lets_him_go() -> void:
	_setup()
	_sabotage.perform(_person)
	_copy()
	check(await until(func() -> bool: return _person.controller == _accident, 4.0), "close call")
	await steps(20)
	check(_person.take_control(self, 20), "fright comes first")
	await steps(5)
	check(_person.look.position.is_zero_approx(), "look is upright again")
	check(not _accident.get_node("Strap").visible, "nothing is stuck anymore")
	check(_person.controller == self, "accident does not take him back")


## In the real level: routine, witnesses, pencil reach, camera.
func test_on_the_floor_it_happens_by_itself_and_the_day_goes_on() -> void:
	var level: Node3D = LEVEL.instantiate()
	without_cutaway(level)
	level.get_node("Round").set("with_furniture_accidents", false)
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	await until(func() -> bool: return get_tree().get_nodes_in_group("staff").size() == 13, 10.0)
	_copier = level.find_child("Copier", true, false)
	_accident = _copier.get_node_or_null("CopierAccident")
	if _accident == null:
		_accident = ACCIDENT.instantiate()
		_copier.add_child(_accident)
	_sabotage = _accident.get_node("Sabotage")

	# The player can reach it, beside the machine and not on the copy spot.
	var player: Consultant = get_tree().get_first_node_in_group("player")
	pocket_pencil(player)
	var map := level.get_world_3d().navigation_map
	await until(func() -> bool: return NavigationServer3D.map_get_closest_point(map, _copier.global_position) != Vector3.ZERO, 5.0)
	var beside := NavigationServer3D.map_get_closest_point(map, _copier.to_global(Vector3(-1.9, 0, 0.4)))
	check(Reach.flat_distance(beside, _sabotage.global_position) < 1.2, "player can stand beside it (%s)" % _copier.to_local(beside))
	var home := player.global_position
	player.global_position = Vector3(beside.x, home.y, beside.z)
	await steps(3)
	check((player.get_node("Pencil") as Pencil)._can_reach(_sabotage), "pencil can reach")
	player.global_position = home
	await steps(3)

	_sabotage.perform(player)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.DONE, 300.0), "hit within five minutes")
	var dead: Array = get_tree().get_nodes_in_group("staff").filter(
			func(person: Person) -> bool: return person.health.is_dead)
	check_equal(dead.size(), 1, "one victim")
	await steps(600)
	check(Spot.of_kind(get_tree(), Spot.Kind.COPIER).is_empty(), "no copy spot anymore")

	# Three minutes on: everyone still does things and nobody goes copying.
	var seen: Dictionary[Person, Dictionary] = {}
	for i in 180:
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.health.is_dead:
				continue
			var activity := Routine.of(person).activity
			check(activity != &"copier", "%s still goes copying" % person.display_name)
			seen.get_or_add(person, {})[activity] = true
		await steps(60)
	check_equal(seen.size(), 12, "the rest lives")
	for person in seen:
		check(seen[person].size() >= 2, "%s stands still at %s" % [person.display_name, seen[person].keys()])



func test_demo_ends_with_a_hit() -> void:
	var demo: Node = load("res://office/accidents/copier/copier_demo.tscn").instantiate()
	stage.add_child(demo)
	var accident: CopierAccident = demo.get_node("Room/Furniture/Copier/CopierAccident")
	check(await until(func() -> bool: return accident.phase == Accident.Phase.DONE, 30.0), "demo ends with a hit")
