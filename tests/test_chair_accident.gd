extends TestCase
## Office chair with a loosened gas spring.

const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://office/furniture/workstation.tscn")
const ACCIDENT := preload("res://office/accidents/chair/chair_accident.tscn")

var _workstation: Workstation
var _accident: ChairAccident
var _sabotage: Sabotage
var _person: Person


func _setup(near_misses: int) -> void:
	add_floor()
	_workstation = WORKSTATION.instantiate()
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_workstation.add_child(_accident)
	stage.add_child(_workstation)
	_sabotage = _accident.get_node("Sabotage")
	_person = _add_person(Vector3(-2, 0, 2))


func _add_person(at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	return person


func _sit() -> void:
	_person.sit_at(_workstation.occupy(), CharacterLook.Action.TYPE)


func _stand() -> void:
	_person.is_seated = false
	_person.global_position = Vector3(-2, 0, 2)


func _launch() -> ChairLaunch:
	return _accident.get_node("Launch")


## Lets it strike and waits until everything lies still.
func _strike() -> void:
	_sabotage.perform(_person)
	_sit()
	check(await until(func() -> bool: return _launch()._step == ChairLaunch.Step.DONE, 8.0), "accident plays out")
	await steps(20)


func _add_wall(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	stage.add_child(body)


func test_without_sabotage_nothing_happens() -> void:
	_setup(0)
	_sit()
	await steps(200)
	check(not _person.health.is_dead, "still alive")
	check_equal(_accident.phase, Accident.Phase.IDLE, "accident sleeps")
	check_equal(_accident._sag, 0.0, "chair does not sink")


func test_first_near_miss_and_a_hit_the_next_time_sitting() -> void:
	_setup(1)
	var seat: Node3D = _workstation.get_node("Chair/Seat")
	var height := seat.position.y
	_sabotage.perform(_person)
	_sit()
	await steps(160)
	check(not _person.health.is_dead and _person.is_seated, "near miss: just stays seated")
	check(seat.position.y < height - 0.1, "chair has sunk")
	check_equal(_accident.phase, Accident.Phase.ARMED, "still armed")
	_stand()
	await steps(70)
	check(absf(seat.position.y - height) < 0.01, "empty chair springs back")
	check(_person.look.transform.is_equal_approx(Transform3D.IDENTITY), "who stands up stands straight again")
	_sit()
	await steps(110)
	check(_person.health.is_dead, "second time is a hit")
	check_equal(_person.health.last_cause, &"office_chair", "cause")


func test_staying_seated_is_also_a_hit() -> void:
	_setup(1)
	_person.add_to_group("staff")
	_sabotage.perform(_person)
	_sit()
	await steps(5 * 60)
	check(not _person.health.is_dead, "not yet after 5 s")
	check(await until(func() -> bool: return _person.health.is_dead, 9.0), "still within the time")


func test_standing_up_in_time_saves() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_sit()
	await steps(30)
	_stand()
	await steps(120)
	check(not _person.health.is_dead, "was already gone")
	check_equal(_accident.phase, Accident.Phase.ARMED, "waits for the next one")


func test_restoring_makes_the_chair_safe_again() -> void:
	_setup(0)
	_sabotage.perform(_person)
	_sit()
	await steps(40)
	_sabotage.restore()
	await steps(240)
	check(not _person.health.is_dead, "still alive")
	check_equal(_accident.phase, Accident.Phase.IDLE, "onschadelijk")
	check(_accident._sag < 0.001, "chair is at height again")


func test_only_the_victim_and_he_ends_on_the_floor() -> void:
	_setup(0)
	var colleague := _add_person(Vector3(2.0, 0, 0.74))
	_sabotage.perform(_person)
	_sit()
	var top := 0.0
	while _launch()._step != ChairLaunch.Step.DONE:
		await get_tree().physics_frame
		top = maxf(top, _person.look.bone_position("Head").y)
	await steps(30)
	check(top > 2.4 and top < 3.0, "head hits the ceiling (%.2f)" % top)
	check(_person.health.is_dead, "victim is dead")
	check(not colleague.health.is_dead, "colleague at 2 m lives")
	check(absf(_person.global_position.y) < 0.02, "lies on the floor")
	check(_person.global_basis.y.dot(Vector3.UP) > 0.999, "lies straight")
	for bone: String in ["Head", "Hips", "Foot.L"]:
		check(absf(_person.look.bone_position(bone).y) < 0.25, "%s lies low" % bone)
	check_equal(_person.look.action, CharacterLook.Action.DEAD, "houding")


func test_lands_inside_a_cramped_room() -> void:
	_setup(0)
	_add_wall(Vector3(0, 1.5, 1.7), Vector3(6, 3, 0.2)) # right behind the chair
	_add_wall(Vector3(1.6, 1.5, 0), Vector3(0.2, 3, 6))
	_add_wall(Vector3(-3.0, 1.5, 0), Vector3(0.2, 3, 6))
	await steps(2)
	await _strike()
	for bone: String in ["Head", "Hips", "Foot.L", "Foot.R"]:
		var at := _person.look.bone_position(bone)
		check(at.z < 1.6 and at.x > -2.9 and at.x < 1.5, "%s inside the walls (%s)" % [bone, at])


func test_colleague_on_the_landing_spot() -> void:
	for enabled: bool in [true, false]:
		_setup(0)
		_accident.can_hit_bystander = enabled
		_workstation.occupy()
		await steps(2)
		var colleague := _add_person(_accident.landing_point() + Vector3(0.4, 0, 0.3))
		await _strike()
		check_equal(colleague.health.is_dead, enabled, "colleague hit")
		for child in stage.get_children():
			child.free()


func test_landing_in_a_live_puddle() -> void:
	_setup(0)
	_workstation.occupy()
	await steps(2)
	var spill: Spill = load("res://core/spill.tscn").instantiate()
	spill.position = _accident.landing_point()
	spill.radius = 0.5 # not reaching under the chair
	stage.add_child(spill)
	spill.add_trait(Traits.Type.POWERED)
	_sabotage.perform(_person)
	_sit()
	var twitched := func() -> bool: return _person.health.is_dead and _person.look.position.y > 0.05
	check(await until(twitched, 8.0), "convulses in the puddle")
	await steps(120)
	check_equal(_person.health.last_cause, &"office_chair", "it was the chair, not the puddle")
	check(_person.look.transform.is_equal_approx(Transform3D.IDENTITY), "after convulsing he lies still")



func test_demo_runs() -> void:
	var demo: Node3D = load("res://office/accidents/chair/chair_demo.tscn").instantiate()
	stage.add_child(demo)
	check(await until(func() -> bool: return demo.get_node("Person").health.is_dead, 14.0), "demo ends with a hit")
