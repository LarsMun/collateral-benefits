extends TestCase
## Besturing van personeel: hogere voorrang wint.


func test_priority() -> void:
	var person: Person = preload("res://people/person.tscn").instantiate()
	add_child(person)
	var routine := RefCounted.new()
	var fright := RefCounted.new()
	check(person.take_control(routine, 0), "dagritme krijgt hem")
	check(person.take_control(fright, 20), "schrik wint")
	check(not person.take_control(routine, 0), "dagritme moet wachten")
	person.release_control(routine)
	check(person.controller == fright, "alleen de houder kan loslaten")
	person.release_control(fright)
	check(person.take_control(routine, 0), "daarna weer vrij")
	person.queue_free()
