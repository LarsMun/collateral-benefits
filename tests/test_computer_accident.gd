extends TestCase

const PERSON := preload("res://people/person.tscn")
const WORKSTATION := preload("res://world/furniture/workstation.tscn")
const ACCIDENT := preload("res://accidents/computer/computer_accident.tscn")
const SPILL := preload("res://accidents/shared/spill.tscn")

var _desk: Workstation
var _accident: ComputerAccident
var _sabotage: Sabotage


func _setup(near_misses: int = 1) -> void:
	add_floor()
	_desk = WORKSTATION.instantiate()
	_desk.seed = 5
	_accident = ACCIDENT.instantiate()
	_accident.near_misses = near_misses
	_accident.buildup_time = 0.4
	_accident.settle_time = 0.2
	_desk.add_child(_accident)
	stage.add_child(_desk)
	_sabotage = _accident.get_node("Sabotage")


func _person(at: Vector3, group: bool = true) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	stage.add_child(person)
	if group:
		person.add_to_group("staff")
	return person


func _typist(group: bool = true) -> Person:
	var person := _person(Vector3.ZERO, group)
	person.sit_at(_desk.occupy(), CharacterLook.Action.TYPE)
	return person


func _clip_of(person: Person) -> String:
	return person.look.get_node("Rig/AnimationPlayer").current_animation


func test_without_sabotage_nothing_happens() -> void:
	_setup(0)
	var person := _typist()
	await steps(120)
	check(not person.health.is_dead, "typing is safe")
	check_equal(_accident.phase, Accident.Phase.IDLE, "not armed")


func test_first_near_miss_then_hit_and_neighbour_lives() -> void:
	_setup()
	var person := _typist()
	var neighbour := _person(_desk.occupy().origin + Vector3(2, 0, 0))
	check(_sabotage.perform(neighbour), "cable can be picked open")
	var near := [0]
	var listener := func(_which: Accident, phase: Accident.Phase) -> void:
		near[0] += int(phase == Accident.Phase.NEAR_MISS)
	Events.accident_phase_changed.connect(listener)
	check(await until(func() -> bool: return near[0] == 1, 3.0), "near miss")
	await steps(3)
	check(not person.health.is_dead, "the first time it just goes well")
	check_equal(_clip_of(person), "shock/flinch", "he flinches")
	await steps(165)
	check_equal(_clip_of(person), "type", "then he keeps typing")
	check(await until(func() -> bool: return person.health.is_dead, 5.0), "the second time is a hit")
	Events.accident_phase_changed.disconnect(listener)
	check_equal(near[0], 1, "exactly one near miss")
	check_equal(person.health.last_cause, &"computer", "cause")
	check(person.controller == _accident, "accident has control")
	await steps(300)
	check(not neighbour.health.is_dead, "neighbour at 2 m lives")
	check(not _accident.get_node("Desk").has_trait(Traits.Type.POWERED), "after the blow the power is off")
	# Slumped forward: head low and above the desk, in front of the seat.
	var head := _desk.to_local(person.look.bone_position("Head"))
	check(head.y > 0.76 and head.y < 1.0, "head lies at desk height (%s)" % head)
	check(absf(head.x) < 0.3 and head.z < 0.45, "head lies at the keyboard (%s)" % head)


func test_someone_standing_or_walking_away_is_not_hit() -> void:
	_setup(0)
	var bystander := _person(_desk.occupy().origin + Vector3(0, 0, 0.1))
	_sabotage.perform(bystander)
	await steps(90)
	check(not bystander.health.is_dead, "standing is not typing")
	bystander.queue_free()
	var person := _typist()
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "run-up")
	person.is_seated = false
	person.global_position += Vector3(0, 0, 3)
	await steps(60)
	check(not person.health.is_dead, "away in time")
	check_equal(_accident.phase, Accident.Phase.ARMED, "stays armed for the next one")


func test_also_finds_someone_outside_the_group() -> void:
	_setup(0)
	var person := _typist(false)
	_sabotage.perform(person)
	check(await until(func() -> bool: return person.health.is_dead, 3.0), "found through the Area3D")


func test_puddle_at_the_desk_strikes_who_stands_in_it() -> void:
	_setup(0)
	var typist := _typist()
	var spill: Spill = SPILL.instantiate()
	spill.radius = 0.6
	spill.position = Vector3(1.3, 0, 0.7)
	stage.add_child(spill)
	var wet := _person(spill.position)
	var dry := _person(Vector3(3.0, 0, 0.7))
	await steps(10)
	_sabotage.perform(dry)
	await steps(10)
	check(not spill.has_trait(Traits.Type.POWERED), "before the blow the puddle is safe")
	check(await until(func() -> bool: return typist.health.is_dead, 3.0), "typist hit")
	await steps(5)
	check(wet.health.is_dead, "who stands in the puddle too")
	check_equal(wet.health.last_cause, Spill.CAUSE, "through the puddle")
	check_equal(_clip_of(wet), "shock/standing", "he convulses standing")
	check(not dry.health.is_dead, "who stands dry does not")
	await steps(100)
	check(not spill.has_trait(Traits.Type.POWERED), "then the puddle is safe again")


func test_restoring_makes_it_harmless() -> void:
	_setup(0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.5, 0)
	lamp.light_energy = 2.0
	stage.add_child(lamp)
	var person := _typist()
	_sabotage.perform(person)
	check(await until(func() -> bool: return _accident.phase == Accident.Phase.BUILDUP, 2.0), "run-up")
	await steps(10)
	var screen: MeshInstance3D = _desk.get_node("Computer/Screen")
	check(screen.get_surface_override_material(0) != null, "screen flickers")
	_sabotage.restore()
	await steps(120)
	check(not person.health.is_dead, "restored in time")
	check_equal(_accident.phase, Accident.Phase.IDLE, "no longer armed")
	check(screen.get_surface_override_material(0) == null, "screen is normal again")
	check(is_equal_approx(lamp.light_energy, 2.0), "lamp burns normally again")
	check(_sabotage.can_perform(), "can be sabotaged again")
