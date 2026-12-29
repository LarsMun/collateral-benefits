extends TestCase

const SPILL := preload("res://accidents/shared/spill.tscn")
const PERSON := preload("res://people/person.tscn")


func _spill(x: float, extra: Array[Traits.Type] = []) -> Spill:
	var spill: Spill = SPILL.instantiate()
	spill.traits = extra.duplicate()
	spill.position.x = x
	stage.add_child(spill)
	return spill


func _cable(x: float) -> Reactive:
	var cable := Reactive.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 0.6, 0.6)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	cable.add_child(collision)
	cable.position.x = x
	stage.add_child(cable)
	return cable


func test_water_plus_power_gives_live_floor() -> void:
	var water := _spill(0.0)
	var cable := _cable(0.8)
	await steps(4)
	check(not water.has_trait(Traits.Type.POWERED), "without power the puddle is safe")
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(water.has_trait(Traits.Type.POWERED), "puddle next to a power source is live")
	check(not water.owns_trait(Traits.Type.POWERED), "the puddle is not a source itself")


func test_power_runs_through_a_chain_and_stops_again() -> void:
	var cable := _cable(0.0)
	var near := _spill(1.0)
	var middle := _spill(2.6)
	var far := _spill(4.2)
	var apart := _spill(9.0)
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(near.has_trait(Traits.Type.POWERED), "first puddle")
	check(middle.has_trait(Traits.Type.POWERED), "second puddle")
	check(far.has_trait(Traits.Type.POWERED), "third puddle")
	check(not apart.has_trait(Traits.Type.POWERED), "separate puddle stays safe")
	middle.queue_free()
	await steps(6)
	check(near.has_trait(Traits.Type.POWERED), "first puddle keeps power")
	check(not far.has_trait(Traits.Type.POWERED), "chain is broken")
	cable.remove_trait(Traits.Type.POWERED)
	await steps(4)
	check(not near.has_trait(Traits.Type.POWERED), "power off")


func test_dry_object_does_not_conduct() -> void:
	var cable := _cable(0.0)
	var dry := _cable(0.4)
	cable.add_trait(Traits.Type.POWERED)
	await steps(4)
	check(not dry.has_trait(Traits.Type.POWERED), "dry object gets no power")
	dry.add_trait(Traits.Type.WET)
	await steps(4)
	check(dry.has_trait(Traits.Type.POWERED), "wet object does")


func test_person_in_puddle_dies_once_power_is_on() -> void:
	add_floor()
	var cable := _cable(0.8)
	_spill(0.0)
	var person: Person = PERSON.instantiate()
	stage.add_child(person)
	await steps(10)
	check(not person.health.is_dead, "water alone is harmless")
	var causes: Array[StringName] = []
	var listener := func(_who: Person, cause: StringName) -> void: causes.append(cause)
	PeopleEvents.person_died.connect(listener)
	cable.add_trait(Traits.Type.POWERED)
	await steps(6)
	PeopleEvents.person_died.disconnect(listener)
	check(person.health.is_dead, "person has died")
	check_equal(causes, [Spill.CAUSE] as Array[StringName], "reported once, with cause")


func test_suds_make_you_slip_but_are_not_deadly() -> void:
	add_floor()
	_spill(0.0, [Traits.Type.SLIPPERY])
	var person: Person = PERSON.instantiate()
	person.position = Vector3(0.0, 0.0, 0.3)
	stage.add_child(person)
	var fell := await until(func() -> bool: return person.is_slipping(), 1.0)
	check(fell, "person slips")
	await steps(90)
	check(not person.health.is_dead, "slipping alone is not deadly")
	check(person.global_position.length() > 1.5, "person slid on")
