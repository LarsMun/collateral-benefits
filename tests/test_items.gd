extends TestCase
## Items, tools for sabotage and being knocked out.


func test_sabotage_eist_gereedschap() -> void:
	var player := Node3D.new()
	stage.add_child(player)
	var sabotage := Sabotage.new()
	sabotage.needs = [&"wrench"]
	stage.add_child(sabotage)
	check(not sabotage.can_be_done_by(player), "without a wrench it fails")
	Items.of(player).add(&"wrench")
	check(sabotage.can_be_done_by(player), "with a wrench it works")


func test_unconscious_and_back() -> void:
	var person: Person = preload("res://people/person.tscn").instantiate()
	stage.add_child(person)
	var routine := RefCounted.new()
	person.take_control(routine, 20)
	check(person.knock_out(1.0), "goes down")
	check(person.is_helpless() and not person.health.is_dead, "unconscious, not dead")
	check(not person.take_control(routine, 20), "nobody else controls him")
	await steps(80)
	check(not person.is_helpless(), "comes round")
	check(person.take_control(routine, 0), "and is free again")
