extends TestCase
## Every outing is a data file: kind of place, shortest and longest stay, animation.

const PERSON := preload("res://people/person.tscn")

## The durations from before the data files; a fixed seed must give the same day.
const BEFORE := {
	&"coffee": [Spot.Kind.COFFEE, 7.0, CharacterLook.Action.DRINK],
	&"lunch": [Spot.Kind.LUNCH, 14.0, CharacterLook.Action.IDLE],
	&"copier": [Spot.Kind.COPIER, 8.0, CharacterLook.Action.INTERACT],
	&"toilet": [Spot.Kind.TOILET, 10.0, CharacterLook.Action.IDLE],
	&"meeting": [Spot.Kind.MEETING, 14.0, CharacterLook.Action.TALK],
	&"window": [Spot.Kind.WINDOW, 9.0, CharacterLook.Action.IDLE],
	&"smoke": [Spot.Kind.SMOKE, 12.0, CharacterLook.Action.IDLE],
}


func test_every_outing_is_a_data_file_with_the_old_values() -> void:
	for id: StringName in BEFORE:
		var errand := Errand.named(id)
		check(errand != null, "%s has a data file" % id)
		if errand == null:
			continue
		var old: Array = BEFORE[id]
		check_equal(errand.kind, old[0], "%s: kind of place" % id)
		check_equal(errand.min_seconds, old[1], "%s: shortest stay" % id)
		check_equal(errand.max_seconds, old[1], "%s: longest stay" % id)
		check_equal(errand.action, old[2], "%s: animation" % id)


func test_the_folder_is_the_list_of_outings() -> void:
	var files: Array[StringName] = []
	for file in ResourceLoader.list_directory(Errand.FOLDER):
		if file.get_extension() == "tres":
			files.append(StringName(file.get_basename()))
	var known: Array[StringName] = []
	known.assign(Errand.all().keys())
	files.sort()
	known.sort()
	check_equal(known, files, "every data file in the folder is an outing, by its file name")
	check(not (Routine as Script).get_script_constant_map().has("ERRANDS"),
			"the routine has no list of outings of its own")


func test_no_errands_found_is_a_clear_error() -> void:
	take_engine_errors()
	var empty := "res://tests/no_errands_here/"
	check(Errand.read_folder(empty).is_empty(), "an empty folder gives no errands")
	var errors := take_engine_errors()
	check(errors.size() == 1 and empty in errors[0], "one error that names the folder: %s" % [errors])
	check(Need.read_folder(empty).is_empty(), "an empty folder gives no needs")
	errors = take_engine_errors()
	check(errors.size() == 1 and empty in errors[0], "one error that names the folder: %s" % [errors])


func test_the_folder_is_read_once() -> void:
	var first := Errand.all()
	check(not first.is_empty(), "the errands are found")
	check(is_same(Errand.all(), first), "asking again does not read the folder again")


func test_a_fixed_stay_draws_no_random_number() -> void:
	seed(7)
	var expected := randf()
	seed(7)
	var seconds := Errand.named(&"coffee").seconds_at(null)
	check_equal(seconds, 7.0, "a fixed stay is exactly that long")
	check_equal(randf(), expected, "and leaves the random numbers as they were")


func test_a_varying_stay_stays_within_its_bounds() -> void:
	var errand := Errand.new()
	errand.min_seconds = 3.0
	errand.max_seconds = 6.0
	var low := INF
	var high := -INF
	for i in 200:
		var seconds := errand.seconds_at(null)
		low = minf(low, seconds)
		high = maxf(high, seconds)
	check(low >= 3.0 and high <= 6.0, "between shortest and longest: %s to %s" % [low, high])
	check(high - low > 1.0, "and it does vary")


func test_a_spot_with_its_own_stay_goes_first() -> void:
	var spot := Spot.new()
	spot.kind = Spot.Kind.COFFEE
	var errand := Errand.named(&"coffee")
	check_equal(errand.seconds_at(spot), 7.0, "a spot without its own stay follows the errand")
	spot.min_seconds = 2.0
	spot.max_seconds = 2.0
	check_equal(errand.seconds_at(spot), 2.0, "a spot with its own stay overrules the errand")
	spot.free()


func test_a_person_stays_as_long_as_his_spot_says() -> void:
	add_floor()
	var spot := Spot.new()
	spot.kind = Spot.Kind.COFFEE
	spot.min_seconds = 1.5
	spot.max_seconds = 1.5
	spot.position = Vector3(2.0, 0.0, 0.0)
	stage.add_child(spot)
	var person: Person = PERSON.instantiate()
	var routine := Routine.new()
	person.add_child(routine)
	stage.add_child(person)
	var outings: Array[StringName] = [&"coffee"]
	routine.plan(outings)
	check(await until(func() -> bool: return routine.activity == &"coffee" \
			and routine.state == Routine.State.BUSY, 10.0), "he goes for coffee")
	var frames := 0
	while routine.activity == &"coffee" and routine.state == Routine.State.BUSY and frames < 600:
		frames += 1
		await get_tree().physics_frame
	var seconds := frames / float(Engine.physics_ticks_per_second)
	check(absf(seconds - 1.5) < 0.2, "he stays the 1.5 s of the spot, not the 7 s of coffee: %.2f s" % seconds)
