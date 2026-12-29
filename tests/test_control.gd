extends TestCase
## Control of staff: higher priority wins.


func test_priority() -> void:
	var person: Person = preload("res://people/person.tscn").instantiate()
	add_child(person)
	var routine := RefCounted.new()
	var fright := RefCounted.new()
	check(person.take_control(routine, 0), "routine gets him")
	check(person.take_control(fright, 20), "schrik wint")
	check(not person.take_control(routine, 0), "routine must wait")
	person.release_control(routine)
	check(person.controller == fright, "only the holder can release")
	person.release_control(fright)
	check(person.take_control(routine, 0), "free again afterwards")
	person.queue_free()
