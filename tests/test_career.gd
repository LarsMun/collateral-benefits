extends TestCase
## Opdracht en saldo blijven bewaard tussen twee keer spelen.

const LEVEL := preload("res://office/play_office.tscn")
const TEST_PATH := "user://test_career.json"


## Elke test die bewaart, gebruikt een eigen bestand en ruimt het daarna op.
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


func test_tests_komen_niet_aan_het_echte_bestand() -> void:
	check_equal(Career.path, "", "zonder venster wordt niets bewaard")
	var before := FileAccess.get_modified_time(Career.SAVE_PATH) if FileAccess.file_exists(Career.SAVE_PATH) else 0
	Career.complete(100)
	var after := FileAccess.get_modified_time(Career.SAVE_PATH) if FileAccess.file_exists(Career.SAVE_PATH) else 0
	check_equal(after, before, "echte bestand niet aangeraakt")
	_clean_up()


func test_na_herstart_zoals_na_de_laatste_ronde() -> void:
	_use_test_file()
	Career.level = 1
	Career.money = 0
	Career.complete(1250)
	Career.complete(3750)
	# Opnieuw opstarten: het geheugen is weg, het bestand niet.
	Career.level = 1
	Career.money = 0
	Career.load_saved()
	check_equal(_state(), [3, 5000], "opdracht en saldo terug")
	Career.complete(2000)
	Career.load_saved()
	check_equal(_state(), [1, 7000], "na de laatste opdracht de eerste, met het geld")
	_clean_up()


func test_afgebroken_ronde_verandert_niets() -> void:
	_use_test_file()
	Career.level = 2
	Career.money = 500
	Career.save()
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	var round: OfficeRound = level.get_node("Round")
	check(await until(func() -> bool: return not round.assignment.targets.is_empty(), 10.0), "ronde loopt")
	# Eén doelwit weg, dan afbreken zonder de lift.
	round.assignment.targets[0].person.health.take_damage(INF, &"computer")
	await steps(5)
	level.free()
	check_equal(_state(), [2, 500], "saldo in het spel onveranderd")
	Career.level = 1
	Career.money = 0
	Career.load_saved()
	check_equal(_state(), [2, 500], "bewaard saldo onveranderd")
	_clean_up()


func test_kapot_of_ontbrekend_bestand_is_een_nieuw_begin() -> void:
	_use_test_file()
	Career.level = 3
	Career.money = 900
	Career.load_saved()
	check_equal(_state(), [1, 0], "geen bestand")
	for text in ["", "{kapot", "[1, 2]", "{\"level\": \"twee\", \"money\": 5}",
			"{\"level\": 9, \"money\": 5}", "{\"level\": 2}", "{\"level\": 2, \"money\": -40}",
			"{\"level\": 1.5, \"money\": 5}"]:
		_write(text)
		Career.level = 3
		Career.money = 900
		Career.load_saved()
		check_equal(_state(), [1, 0], "nieuw begin bij: " + text)
	_clean_up()


func test_opnieuw_beginnen_vraagt_bevestiging() -> void:
	_use_test_file()
	Career.level = 3
	Career.money = 900
	Career.save()
	var menu := PauseMenu.new()
	menu.reloads_scene = false
	stage.add_child(menu)
	menu.ask_start_over()
	check(menu._confirm.visible and not menu._start_over.visible, "eerst de vraag")
	check_equal(_state(), [3, 900], "nog niets veranderd")
	menu.cancel_start_over()
	check(not menu._confirm.visible and menu._start_over.visible, "vraag weg")
	Career.load_saved()
	check_equal(_state(), [3, 900], "nee laat alles staan")
	menu._start_over.pressed.emit()
	for button in menu._confirm.find_children("*", "Button", true, false):
		if (button as Button).text == "MENU_START_OVER_YES":
			(button as Button).pressed.emit()
	check_equal(_state(), [1, 0], "ja begint opnieuw")
	Career.level = 2
	Career.load_saved()
	check_equal(_state(), [1, 0], "ook bewaard")
	_clean_up()


func test_gekozen_opdracht_meteen_bewaard() -> void:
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
	check_equal(_state(), [3, 400], "opdracht bewaard, saldo gelijk")
	_clean_up()
