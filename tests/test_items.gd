extends TestCase
## Voorwerpen, gereedschap voor sabotage en bewusteloos raken.


func test_sabotage_eist_gereedschap() -> void:
	var player := Node3D.new()
	stage.add_child(player)
	var sabotage := Sabotage.new()
	sabotage.needs = [&"wrench"]
	stage.add_child(sabotage)
	check(not sabotage.can_be_done_by(player), "zonder steeksleutel lukt het niet")
	Items.of(player).add(&"wrench")
	check(sabotage.can_be_done_by(player), "met steeksleutel wel")


func test_bewusteloos_en_weer_bij() -> void:
	var person: Person = preload("res://people/person.tscn").instantiate()
	stage.add_child(person)
	var routine := RefCounted.new()
	person.take_control(routine, 20)
	check(person.knock_out(1.0), "gaat neer")
	check(person.is_helpless() and not person.health.is_dead, "bewusteloos, niet dood")
	check(not person.take_control(routine, 20), "niemand anders bestuurt hem")
	await steps(80)
	check(not person.is_helpless(), "komt bij")
	check(person.take_control(routine, 0), "en is weer vrij")
