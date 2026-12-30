extends TestCase
## RoundSetup on its own, without a level.


func test_freed_target_is_no_target() -> void:
	var assignment := Assignment.new()
	var dossier := Dossier.new()
	dossier.target = StaffProfile.new()
	var person := Person.new()
	dossier.target.person = person
	assignment.dossiers.append(dossier)
	var setup := RoundSetup.new()
	setup.assignment = assignment
	check_equal(setup._current_target(), person, "the living target is found")
	person.free()
	var found: Variant = setup._current_target()
	check(typeof(found) == TYPE_NIL, "a freed target is no target: null, not a freed object")
	setup.free()
	assignment.free()
