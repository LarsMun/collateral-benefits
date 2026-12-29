extends TestCase
## Assignment and balance are kept between two play sessions.

const LEVEL := preload("res://office/play_office.tscn")
const TEST_PATH := "user://test_career.json"


## Every test that saves uses its own file and cleans it up afterwards.
func _use_test_file() -> void:
	Career.path = TEST_PATH
	DirAccess.remove_absolute(TEST_PATH)


func _clean_up() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	Career.path = ""
	Career.level = 1
	Career.money = 0


func _write(text: String) -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _state() -> Array[int]:
	return [Career.level, Career.money]


func test_tests_do_not_touch_the_real_file() -> void:
	check_equal(Career.path, "", "without a window nothing is saved")
	var before := FileAccess.get_modified_time(Career.SAVE_PATH) if FileAccess.file_exists(Career.SAVE_PATH) else 0
	Career.complete(100)
	var after := FileAccess.get_modified_time(Career.SAVE_PATH) if FileAccess.file_exists(Career.SAVE_PATH) else 0
	check_equal(after, before, "real file not touched")
	_clean_up()


func test_after_restart_as_after_the_last_round() -> void:
	_use_test_file()
	Career.level = 1
	Career.money = 0
	Career.complete(1250)
	Career.complete(3750)
	# Starting again: the memory is gone, the file is not.
	Career.level = 1
	Career.money = 0
	Career.load_saved()
	check_equal(_state(), [3, 5000], "assignment and balance back")
	Career.complete(2000)
	Career.load_saved()
	check_equal(_state(), [1, 7000], "after the last assignment the first, with the money")
	_clean_up()


func test_aborted_round_changes_nothing() -> void:
	_use_test_file()
	Career.level = 2
	Career.money = 500
	Career.save()
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	var round: OfficeRound = level.get_node("Round")
	check(await until(func() -> bool: return not round.assignment.targets.is_empty(), 10.0), "round is running")
	# One target gone, then abort without the lift.
	round.assignment.targets[0].person.health.take_damage(INF, &"computer")
	await steps(5)
	level.free()
	check_equal(_state(), [2, 500], "balance in the game unchanged")
	Career.level = 1
	Career.money = 0
	Career.load_saved()
	check_equal(_state(), [2, 500], "saved balance unchanged")
	_clean_up()


func test_broken_or_missing_file_is_a_new_start() -> void:
	_use_test_file()
	Career.level = 3
	Career.money = 900
	Career.load_saved()
	check_equal(_state(), [1, 0], "no file")
	for text in ["", "{broken", "[1, 2]", "{\"level\": \"two\", \"money\": 5}",
			"{\"level\": 9, \"money\": 5}", "{\"level\": 2}", "{\"level\": 2, \"money\": -40}",
			"{\"level\": 1.5, \"money\": 5}"]:
		_write(text)
		Career.level = 3
		Career.money = 900
		Career.load_saved()
		check_equal(_state(), [1, 0], "new start with: " + text)
	_clean_up()


func test_starting_over_asks_for_confirmation() -> void:
	_use_test_file()
	Career.level = 3
	Career.money = 900
	Career.save()
	var menu := PauseMenu.new()
	menu.reloads_scene = false
	stage.add_child(menu)
	menu.ask_start_over()
	check(menu._confirm.visible and not menu._start_over.visible, "first the question")
	check_equal(_state(), [3, 900], "nothing changed yet")
	menu.cancel_start_over()
	check(not menu._confirm.visible and menu._start_over.visible, "question gone")
	Career.load_saved()
	check_equal(_state(), [3, 900], "no leaves everything")
	menu._start_over.pressed.emit()
	for button in menu._confirm.find_children("*", "Button", true, false):
		if (button as Button).text == "MENU_START_OVER_YES":
			(button as Button).pressed.emit()
	check_equal(_state(), [1, 0], "yes starts over")
	Career.level = 2
	Career.load_saved()
	check_equal(_state(), [1, 0], "also saved")
	_clean_up()


func test_chosen_assignment_saved_at_once() -> void:
	_use_test_file()
	Career.level = 1
	Career.money = 400
	Career.save()
	var menu := PauseMenu.new()
	menu.reloads_scene = false
	stage.add_child(menu)
	menu.choose_level(3)
	Career.level = 1
	Career.money = 0
	Career.load_saved()
	check_equal(_state(), [3, 400], "assignment saved, balance the same")
	_clean_up()
