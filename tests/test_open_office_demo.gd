extends TestCase


func test_staff_work_and_walk_around() -> void:
	var demo: Node3D = load("res://office/open_office_demo.tscn").instantiate()
	stage.add_child(demo)
	await steps(60)
	var people := get_tree().get_nodes_in_group("people")
	check_equal(people.size(), 11, "number of employees")
	var seated := people.filter(func(person: Person) -> bool: return person.is_seated)
	check_equal(seated.size(), 7, "number seated")
	for person: Person in seated:
		var hips := person.look.bone_position("Hips").y
		check(absf(hips - 0.55) < 0.2, "does not sit at chair height: %.2f" % hips)
	var walkers := people.filter(func(person: Person) -> bool: return not person.is_seated)
	var walked := {}
	var last := {}
	for person: Person in walkers:
		last[person] = person.global_position
		walked[person] = 0.0
	for i in 60:
		await steps(30)
		for person: Person in walkers:
			walked[person] += last[person].distance_to(person.global_position)
			last[person] = person.global_position
	for person: Person in walkers:
		check(walked[person] > 8.0, "walks too little: %.1f m at %s" % [walked[person], person.global_position])
		check(absf(person.global_position.x) < 11.0 and absf(person.global_position.z) < 4.0, "outside the room")
