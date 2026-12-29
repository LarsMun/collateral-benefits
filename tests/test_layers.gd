extends TestCase
## Guards the six layers of docs/architectuur.md: a file only knows its own layer
## and the layers below it. Upwards only goes through signals. Files below the
## level layer also never use a fixed path to a place in a level.
## What is wrong today is in tests/layer_exceptions.gd. That list may only get
## shorter: an exception that is no longer needed fails as well.

const Exceptions := preload("res://tests/layer_exceptions.gd")

const BASE := 1
const WORLD := 2
const ACCIDENTS := 4
const PEOPLE := 3
const RULES := 5
const LEVELS := 6
const NAMES := {1: "base", 2: "world", 3: "people and player", 4: "accidents", 5: "rules and screens", 6: "levels"}

## Layer per folder. The longest matching prefix wins.
const LAYER_OF := {
	"res://core/": BASE,
	"res://components/": BASE,
	"res://effects/": BASE,
	"res://audio/": BASE,
	"res://materials/": BASE,
	"res://text/": BASE,
	"res://icon.svg": BASE,
	"res://world/": WORLD,
	"res://people/": PEOPLE,
	"res://player/": PEOPLE,
	"res://security/": PEOPLE,
	"res://accidents/": ACCIDENTS,
	"res://round/": RULES,
	"res://dossier/": RULES,
	"res://ui/": RULES,
	"res://office/": LEVELS,
}
## Inside the people layer, staff and player only know each other through the
## shared person code (no side). Longest matching prefix wins.
const SHARED := 0
const STAFF := 1
const PLAYER := 2
const SIDES := {0: "shared person", 1: "staff", 2: "player"}
const SIDE_OF := {
	"res://people/staff/": STAFF,
	"res://people/handyman/": STAFF,
	"res://people/fight/": STAFF,
	## The roles are staff; their template is shared, a profile holds one.
	"res://people/roles/": STAFF,
	"res://people/roles/staff_role.gd": SHARED,
	"res://security/": STAFF,
	"res://player/": PLAYER,
}
## Inside the accidents layer, every folder is one accident that knows no other.
## What more of them use is in the shared folder.
const ACCIDENTS_FOLDER := "res://accidents/"
const SHARED_ACCIDENT := "shared"
## Demo scenes put a small level together; they belong to the level layer,
## but only in the folders that may hold one.
const LEVEL_FILES := ["_demo.gd", "_demo.tscn"]
const DEMO_FOLDERS := ["res://accidents/", "res://office/"]
## Single test scenes outside those folders that are a small level too.
const LEVEL_SCENES := ["res://world/look/look_test.tscn"]
## The top nodes of a level under which its places hang.
const LEVEL_ROOTS := ["Floor", "Rooms", "Corridor"]
const SKIPPED := ["res://tests"]


func test_every_file_has_a_layer() -> void:
	var files := _source_files()
	check(files.size() > 100, "the scan finds the game's files (%d)" % files.size())
	for file in files:
		check(layer_of(file) > 0, "%s has no layer; add its folder to LAYER_OF" % file)


func test_no_reference_to_a_higher_layer() -> void:
	check(_class_files().size() > 50, "the scan knows the class names")
	var found := _upward_references()
	for key: String in found:
		check(Exceptions.UPWARD.has(key), found[key])


func test_no_fixed_path_into_a_level() -> void:
	var found := _level_paths()
	check(layer_of("res://office/office_floor.tscn") == LEVELS, "the office floor is a level")
	for key: String in found:
		check(Exceptions.LEVEL_PATHS.has(key), found[key])


func test_every_exception_is_still_needed() -> void:
	for list: Dictionary in [Exceptions.UPWARD, Exceptions.LEVEL_PATHS]:
		for key: String in list:
			check(str(list[key]) != "", "exception without a reason: %s" % key)
	var upward := _upward_references()
	for key: String in Exceptions.UPWARD:
		check(upward.has(key), "exception no longer needed, remove it from tests/layer_exceptions.gd: %s" % key)
	var paths := _level_paths()
	for key: String in Exceptions.LEVEL_PATHS:
		check(paths.has(key), "exception no longer needed, remove it from tests/layer_exceptions.gd: %s" % key)


func test_detects_a_reference_upwards() -> void:
	var classes := {"OfficeRound": "res://round/office_round.gd"}
	var source := "var round: OfficeRound # OfficeRound\nconst A := preload(\"res://ui/office_hud.tscn\")\nvar b := \"OfficeRound\"\n"
	var found := _upward_in("res://core/example.gd", source, classes)
	check_equal(found.size(), 2, "a class and a path upwards, not the comment or the text")
	check(found.has("res://core/example.gd -> res://round/office_round.gd"), "names the class's file")
	var message: String = found.get("res://core/example.gd -> res://ui/office_hud.tscn", "")
	check(message.contains("res://core/example.gd") and message.contains("res://ui/office_hud.tscn"), "message names file and target: " + message)
	check(_upward_in("res://round/office_round.gd", "var s: Spot\n", {"Spot": "res://world/spot.gd"}).is_empty(), "downwards is fine")
	check(_upward_in("res://security/a.gd", "var p: Pencil\n", {"Pencil": "res://player/toolkit/pencil.gd"}).size() == 1, "staff may not know the player")
	check(_upward_in("res://player/a.gd", "var r: Routine\n", {"Routine": "res://people/staff/routine.gd"}).size() == 1, "the player may not know the staff")
	check(_upward_in("res://people/person.gd", "var f: Fight\n", {"Fight": "res://player/toolkit/fight/fight.gd"}).size() == 1, "shared person code knows neither side")
	check(_upward_in("res://player/a.gd", "var p: Person\n", {"Person": "res://people/person.gd"}).is_empty(), "both sides may use the shared person code")
	var coffee_uses_chair := _upward_in("res://accidents/coffee/a.gd", "var p: ChairPlan\n", {"ChairPlan": "res://accidents/chair/chair_plan.gd"})
	check(coffee_uses_chair.size() == 1, "one accident may not know another")
	check(_upward_in("res://accidents/coffee/a.gd", "var p: Spill\n", {"Spill": "res://accidents/shared/spill.gd"}).is_empty(), "every accident may use the shared folder")
	check(_upward_in("res://accidents/coffee/a.gd", "var p: CoffeeFault\n", {"CoffeeFault": "res://accidents/coffee/coffee_fault.gd"}).is_empty(), "an accident knows itself")
	check(_upward_in("res://accidents/shared/a.gd", "var p: ChairPlan\n", {"ChairPlan": "res://accidents/chair/chair_plan.gd"}).size() == 1, "the shared folder knows no single accident")
	check(_upward_in("res://accidents/cake/cake_demo.gd", "var p: ChairPlan\n", {"ChairPlan": "res://accidents/chair/chair_plan.gd"}).is_empty(), "a demo is a level and may combine accidents")
	check(_upward_in("res://core/a.tscn", "[ext_resource type=\"Script\" path=\"res://people/person.gd\" id=\"1\"]\n", {}).size() == 1, "scenes count too")


func test_detects_a_fixed_level_path() -> void:
	var source := "const A := ^\"Floor/Rooms/Canteen/Cake\"\nvar b = get_node(\"Rooms/Toilets\")\nvar c = $Corridor/Lift\nvar d = $Body/Mesh # Floor/Rooms\n"
	var found := _level_paths_in("res://accidents/x.gd", source)
	check_equal(found.size(), 3, "three paths into the level, not one inside its own scene")
	check(found.has("res://accidents/x.gd: Floor/Rooms/Canteen/Cake"), "names file and path")
	check(_level_paths_in("res://office/play_demo.gd", source).is_empty(), "a level may use its own paths")


func test_demos_only_count_as_level_where_allowed() -> void:
	check_equal(layer_of("res://accidents/cake/cake_demo.gd"), LEVELS, "a demo among the accidents is a level")
	check_equal(layer_of("res://office/open_office_demo.tscn"), LEVELS, "a demo in the office is a level")
	check_equal(layer_of("res://core/sneaky_demo.gd"), BASE, "a demo in core stays in core")
	check_equal(layer_of("res://world/look/look_test.tscn"), LEVELS, "the look test scene is a level")


## Layer of a res:// path, or 0 when it has none.
static func layer_of(path: String) -> int:
	if path in LEVEL_SCENES:
		return LEVELS
	for folder: String in DEMO_FOLDERS:
		if path.begins_with(folder):
			for ending: String in LEVEL_FILES:
				if path.ends_with(ending):
					return LEVELS
	var best := ""
	for prefix: String in LAYER_OF:
		if path.begins_with(prefix) and prefix.length() > best.length():
			best = prefix
	return LAYER_OF.get(best, 0)


func _upward_references() -> Dictionary:
	var classes := _class_files()
	var found := {}
	for file in _source_files():
		found.merge(_upward_in(file, FileAccess.get_file_as_string(file), classes))
	return found


func _level_paths() -> Dictionary:
	var found := {}
	for file in _source_files():
		if file.ends_with(".gd"):
			found.merge(_level_paths_in(file, FileAccess.get_file_as_string(file)))
	return found


## References from one file to a higher layer: "file -> target" with a message.
func _upward_in(file: String, source: String, classes: Dictionary) -> Dictionary:
	var own := layer_of(file)
	var targets: PackedStringArray = []
	if file.ends_with(".tscn"):
		var paths := RegEx.create_from_string("path=\"(res://[^\"]+)\"")
		for result in paths.search_all(source):
			targets.append(result.get_string(1))
	else:
		var parts := _split(source)
		for literal: String in parts.literals:
			if literal.begins_with("res://"):
				targets.append(literal)
		var names := RegEx.create_from_string("(?<![.\\w])[A-Z]\\w*")
		for result in names.search_all(parts.code):
			var target: String = classes.get(result.get_string(), "")
			if target != "":
				targets.append(target)
	var found := {}
	var side := side_of(file)
	for target in targets:
		var layer := layer_of(target)
		if target != file and layer > own:
			found["%s -> %s" % [file, target]] = "%s (layer %d, %s) refers to %s (layer %d, %s)" % [
					file, own, NAMES.get(own, "?"), target, layer, NAMES.get(layer, "?")]
		elif own == PEOPLE and layer == PEOPLE and side_of(target) != SHARED and side_of(target) != side:
			found["%s -> %s" % [file, target]] = "%s (%s) refers to %s (%s); go through the shared person code" % [
					file, SIDES[side], target, SIDES[side_of(target)]]
		elif own == ACCIDENTS and layer == ACCIDENTS and accident_of(target) != "" \
				and accident_of(target) != accident_of(file):
			found["%s -> %s" % [file, target]] = "%s refers to %s, another accident; move what both use to accidents/shared/" % [
					file, target]
	return found


## The accident a file belongs to, or "" for the shared folder and everything else.
static func accident_of(path: String) -> String:
	if layer_of(path) != ACCIDENTS:
		return ""
	var folder := path.trim_prefix(ACCIDENTS_FOLDER).get_slice("/", 0)
	return "" if folder == SHARED_ACCIDENT or not path.trim_prefix(ACCIDENTS_FOLDER).contains("/") else folder


## Side within the people layer: staff, player, or the shared person code.
static func side_of(path: String) -> int:
	if layer_of(path) != PEOPLE:
		return SHARED
	var best := ""
	for prefix: String in SIDE_OF:
		if path.begins_with(prefix) and prefix.length() > best.length():
			best = prefix
	return SIDE_OF.get(best, SHARED)


## Fixed paths to a place in a level, in files below the level layer.
func _level_paths_in(file: String, source: String) -> Dictionary:
	var found := {}
	if layer_of(file) >= LEVELS:
		return found
	var parts := _split(source)
	var paths: PackedStringArray = []
	for literal: String in parts.literals:
		paths.append(literal)
	for result in RegEx.create_from_string("\\$([\\w/]+)").search_all(parts.code):
		paths.append(result.get_string(1))
	for path in paths:
		if path.get_slice("/", 0) in LEVEL_ROOTS:
			found["%s: %s" % [file, path]] = "%s has a fixed path into a level: %s" % [file, path]
	return found


## Splits GDScript into code without comments and strings, and the strings.
static func _split(source: String) -> Dictionary:
	var code := ""
	var literals: PackedStringArray = []
	var i := 0
	var size := source.length()
	while i < size:
		var c := source[i]
		if c == "#":
			while i < size and source[i] != "\n":
				i += 1
			continue
		if c == "\"" or c == "'":
			var quote := c.repeat(3) if source.substr(i, 3) == c.repeat(3) else c
			i += quote.length()
			var text := ""
			while i < size and source.substr(i, quote.length()) != quote:
				if source[i] == "\\":
					i += 1
				if i < size:
					text += source[i]
				i += 1
			i += quote.length()
			literals.append(text)
			code += " "
			continue
		code += c
		i += 1
	return {"code": code, "literals": literals}


## Which file declares each class_name.
func _class_files() -> Dictionary:
	var classes := {}
	var declaration := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	for file in _source_files():
		if file.ends_with(".gd"):
			var result := declaration.search(FileAccess.get_file_as_string(file))
			if result != null:
				classes[result.get_string(1)] = file
	return classes


## Every .gd and .tscn outside tests/.
func _source_files(folder: String = "res://") -> PackedStringArray:
	var files: PackedStringArray = []
	for name in DirAccess.get_directories_at(folder):
		var path := folder.path_join(name)
		if not name.begins_with(".") and not path in SKIPPED:
			files.append_array(_source_files(path))
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd") or name.ends_with(".tscn") or name.ends_with(".tres"):
			files.append(folder.path_join(name))
	return files
