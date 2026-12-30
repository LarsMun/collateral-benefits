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
	"res://levels/": LEVELS,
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
## The level scenes whose node names code below the level layer may not use.
const LEVEL_FOLDERS := ["res://office/", "res://levels/"]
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


func test_no_call_group_to_a_higher_layer() -> void:
	var owners := _group_owners()
	var constants := _class_constants()
	check(owners.get("office_hud", 0) == RULES, "the scan knows the HUD's group: " + str(owners))
	check_equal(owners.get("item_sources", 0), WORLD, "the scan knows a group added via a constant of another class")
	check_equal(owners.get("in_hand", 0), ACCIDENTS, "the scan knows a group another node is put in via a constant")
	check_equal(owners.get("loose_places", 0), RULES, "the scan knows a group added via its own constant")
	check_equal(owners.get("cakes", 0), WORLD, "the scan knows a group set in a scene")
	for file in _source_files():
		if file.ends_with(".gd"):
			for message: String in _group_calls_in(file, FileAccess.get_file_as_string(file), owners, constants):
				check(false, message)


func test_detects_a_call_group_upwards() -> void:
	var owners := _group_owners_in("res://ui/hud.gd", "func _ready() -> void:\n\tadd_to_group(\"office_hud\")\n\tadd_to_group(&\"clipboard\")\n")
	owners.merge(_group_owners_in("res://world/rig.gd", "\tadd_to_group(\"camera_rig\")\n"))
	check_equal(owners, {"office_hud": RULES, "clipboard": RULES, "camera_rig": WORLD}, "add_to_group says who owns a group")
	var source := "get_tree().call_group(\"office_hud\", \"announce\", \"x\")\nget_tree().call_group(&\"clipboard\", &\"close\")\n# get_tree().call_group(\"office_hud\", \"say\")\n"
	var found := _group_calls_in("res://people/speech.gd", source, owners)
	check_equal(found.size(), 2, "both calls up, not the comment: " + str(found))
	check(found.size() > 0 and found[0].contains("office_hud") and found[0].contains("res://people/speech.gd"), "names file and group")
	check(_group_calls_in("res://accidents/x/x.gd", "get_tree().call_group(\"camera_rig\", \"shake\", 0.1)\n", owners).is_empty(),
			"a group of a lower layer is fine")
	check(_group_calls_in("res://round/round_end.gd", source, owners).is_empty(), "the same layer is fine")


func test_detects_a_call_group_to_a_group_from_a_constant() -> void:
	var constants := {"Hud": {"GROUP": "office_hud"}, "Rig": {"GROUP": "camera_rig"}}
	var owners := _group_owners_in("res://ui/hud.gd", "class_name Hud\nconst GROUP := &\"office_hud\"\nfunc _ready() -> void:\n\tadd_to_group(GROUP)\n")
	check_equal(owners, {"office_hud": RULES}, "add_to_group with its own constant")
	owners = _group_owners_in("res://ui/sheet.gd", "\tsheet.add_to_group(Hud.GROUP)\n\tadd_to_group(group_name)\n", constants)
	check_equal(owners, {"office_hud": RULES}, "add_to_group with another class's constant; a variable is left out")
	var source := "get_tree().call_group(Hud.GROUP, \"announce\", \"x\")\n"
	var found := _group_calls_in("res://people/speech.gd", source, owners, constants)
	check_equal(found.size(), 1, "call_group with another class's constant: " + str(found))
	check(found.size() > 0 and found[0].contains("office_hud"), "names the resolved group")
	source = "const TARGET: StringName = &\"office_hud\"\nfunc f() -> void:\n\tget_tree().call_group(TARGET, &\"say\")\n"
	check_equal(_group_calls_in("res://people/speech.gd", source, owners, constants).size(), 1, "call_group with its own constant")
	check(_group_calls_in("res://accidents/x/x.gd", "get_tree().call_group(Rig.GROUP, \"shake\")\n", {"camera_rig": WORLD}, constants).is_empty(),
			"a constant group of a lower layer is fine")


func test_detects_a_call_group_to_a_group_from_a_scene() -> void:
	var scene := "[node name=\"Hud\" type=\"Control\" groups=[\"office_hud\", \"screens\"]]\n[node name=\"Label\" type=\"Label\" parent=\".\"]\ntext = \"groups=[\\\"fake\\\"]\"\n"
	var owners := _scene_group_owners_in("res://ui/hud.tscn", scene)
	check_equal(owners, {"office_hud": RULES, "screens": RULES}, "groups on a node line of a scene, not in a property")
	var found := _group_calls_in("res://world/alarm/fire_alarm.gd", "get_tree().call_group(\"screens\", \"flash\")\n", owners)
	check_equal(found.size(), 1, "a call to a group set in a higher scene: " + str(found))


func test_a_hash_in_a_string_is_no_comment() -> void:
	var owners := {"office_hud": RULES}
	var source := "get_tree().call_group(\"office_hud\", \"say\", \"#1\"); get_tree().call_group(\"office_hud\", \"say\") # call_group(\"office_hud\")\n"
	check_equal(_group_calls_in("res://people/speech.gd", source, owners).size(), 2, "both calls after a # in a string, not the comment")
	check_equal(_split_comments("var a := \"x # y\" # z\n"), "var a := \"x # y\" \n", "keeps the string, drops the comment")


func test_no_fixed_path_into_a_level() -> void:
	var found := _level_paths()
	check(layer_of("res://office/office_floor.tscn") == LEVELS, "the office floor is a level")
	for key: String in found:
		check(Exceptions.LEVEL_PATHS.has(key), found[key])


func test_no_name_from_another_scene() -> void:
	var found := _foreign_names()
	check(_scenes().size() > 50, "the scan reads the scenes")
	for key: String in found:
		check(Exceptions.FOREIGN_NAMES.has(key), found[key])


func test_every_exception_is_still_needed() -> void:
	# The lists may be empty; then this only shows the scan ran.
	check(_class_files().size() > 50, "the scan knows the class names")
	for list: Dictionary in [Exceptions.UPWARD, Exceptions.LEVEL_PATHS, Exceptions.FOREIGN_NAMES]:
		for key: String in list:
			check(str(list[key]) != "", "exception without a reason: %s" % key)
	var upward := _upward_references()
	for key: String in Exceptions.UPWARD:
		check(upward.has(key), "exception no longer needed, remove it from tests/layer_exceptions.gd: %s" % key)
	var paths := _level_paths()
	for key: String in Exceptions.LEVEL_PATHS:
		check(paths.has(key), "exception no longer needed, remove it from tests/layer_exceptions.gd: %s" % key)
	var names := _foreign_names()
	for key: String in Exceptions.FOREIGN_NAMES:
		check(names.has(key), "exception no longer needed, remove it from tests/layer_exceptions.gd: %s" % key)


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


func test_detects_a_name_from_another_scene() -> void:
	var scenes := {
		"res://office/floor/canteen.tscn": _scene_of("[node name=\"Canteen\" type=\"Node3D\"]\n[node name=\"Furniture\" type=\"Node3D\" parent=\".\"]\n[node name=\"ServerRoom\" type=\"Node3D\" parent=\".\"]\n[node name=\"Chair\" type=\"Node3D\" parent=\".\"]\n"),
		"res://world/chair.tscn": _scene_of("[node name=\"Chair\" type=\"Node3D\"]\n"),
		"res://office/play_demo.tscn": _scene_of("[node name=\"Demo\" type=\"Node3D\"]\n"),
		"res://world/look/shell.tscn": _scene_of("[node name=\"Shell\" type=\"Node3D\"]\n[node name=\"LooseWindow\" type=\"Node3D\" parent=\".\"]\n"),
		"res://accidents/x/x.tscn": _scene_of("[ext_resource type=\"Script\" path=\"res://accidents/x/x.gd\" id=\"1\"]\n[ext_resource type=\"PackedScene\" path=\"res://world/look/shell.tscn\" id=\"2\"]\n[node name=\"X\" type=\"Node3D\"]\nscript = ExtResource(\"1\")\n[node name=\"Shell\" parent=\".\" instance=ExtResource(\"2\")]\n"),
	}
	var source := "var a = get_node(\"../Canteen/Furniture\")\nvar b = find_child(\"LooseWindow\")\nvar c = $Shell/LooseWindow\nvar d = \"ACTION_CANTEEN\"\nvar e = \"Canteen is closed\" # Canteen\n"
	var found := _foreign_names_in("res://accidents/x/x.gd", source, scenes)
	check(found.has("res://accidents/x/x.gd: Canteen"), "a room of a level is someone else's: " + str(found.keys()))
	check(found.has("res://accidents/x/x.gd: Furniture"), "so is a node inside it")
	check(not found.has("res://accidents/x/x.gd: LooseWindow"), "a node of a scene it instantiates itself is its own")
	check(_foreign_names_in("res://accidents/x/x.gd", "var a = $ServerRoom\n", scenes).size() == 1, "a room is never its own")
	check_equal(found.size(), 2, "not a text code, a sentence or a comment")
	check(_foreign_names_in("res://accidents/y/y.gd", "var b = $Shell\nvar c = $Demo\nvar d = $Chair\n", scenes).is_empty(),
			"only names that only a level scene has count, not from a demo or a building block")
	check(_foreign_names_in("res://accidents/y/y.gd", "var b = find_child(\"ServerRoom\")\n", scenes).size() == 1,
			"searching someone else's scene is wrong")
	check(_foreign_names_in("res://accidents/y/y.gd", "func f() -> void:\n\tnode.name = \"Canteen\"\n\tif has_node(\"Canteen\"): pass\n", scenes).is_empty(),
			"a name it gives a node itself is its own")
	check(_foreign_names_in("res://office/y.gd", "var a = $Canteen\n", scenes).is_empty(), "a level may use any name")


func test_demos_only_count_as_level_where_allowed() -> void:
	check_equal(layer_of("res://accidents/cake/cake_demo.gd"), LEVELS, "a demo among the accidents is a level")
	check_equal(layer_of("res://office/open_office_demo.tscn"), LEVELS, "a demo in the office is a level")
	check_equal(layer_of("res://core/sneaky_demo.gd"), BASE, "a demo in core stays in core")
	check_equal(layer_of("res://world/look/look_test.tscn"), LEVELS, "the look test scene is a level")


func test_the_test_level_is_a_level() -> void:
	const PATH := "res://levels/test_level/test_level.tscn"
	check_equal(layer_of(PATH), LEVELS, "the test level is in the level layer")
	check(is_level_scene(PATH), "its node names count as a level's")
	var scenes := _scenes()
	check(_foreign_names_in("res://round/y.gd", "var a = $Pantry\n", scenes).has("res://round/y.gd: Pantry"),
			"code below the level layer may not look up its rooms")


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


## Group name -> layer, for every group a file adds itself to (a literal name or
## a constant, its own or ClassName.CONST) and every group a scene sets on a node.
## The lowest layer that adds it owns it.
func _group_owners() -> Dictionary:
	var constants := _class_constants()
	var owners := {}
	for file in _source_files():
		var found := {}
		if file.ends_with(".gd"):
			found = _group_owners_in(file, FileAccess.get_file_as_string(file), constants)
		elif file.ends_with(".tscn"):
			found = _scene_group_owners_in(file, FileAccess.get_file_as_string(file))
		for group: String in found:
			owners[group] = mini(owners.get(group, LEVELS), layer_of(file))
	return owners


static func _group_owners_in(file: String, source: String, class_constants: Dictionary = {}) -> Dictionary:
	var owners := {}
	for group in _group_arguments("add_to_group", source, class_constants):
		owners[group] = layer_of(file)
	return owners


## The groups a scene puts its nodes in: groups=["a", "b"] on a [node] line.
static func _scene_group_owners_in(file: String, text: String) -> Dictionary:
	var owners := {}
	var name := RegEx.create_from_string("\"(\\w+)\"")
	for result in RegEx.create_from_string("(?m)^\\[node [^\\n]*groups=\\[([^\\]]*)\\]").search_all(text):
		for group in name.search_all(result.get_string(1)):
			owners[group.get_string(1)] = layer_of(file)
	return owners


## Messages for every call_group from this file to a group of a higher layer.
static func _group_calls_in(file: String, source: String, owners: Dictionary, class_constants: Dictionary = {}) -> PackedStringArray:
	var found: PackedStringArray = []
	var own := layer_of(file)
	for group in _group_arguments("call_group", source, class_constants):
		var layer: int = owners.get(group, 0)
		if layer > own:
			found.append("%s (layer %d) calls group %s of layer %d (%s); send a signal instead" % [
					file, own, group, layer, NAMES.get(layer, "?")])
	return found


## The group names passed as first argument to a function, outside comments:
## a literal, a constant of the file itself, or ClassName.CONST. Names that
## cannot be resolved (a variable) are left out.
static func _group_arguments(function: String, source: String, class_constants: Dictionary) -> PackedStringArray:
	var code := _split_comments(source)
	var own := _constants_in(source)
	var groups: PackedStringArray = []
	var call := RegEx.create_from_string(
			"\\b%s\\(\\s*(?:&?\"(\\w+)\"|(\\w+)\\.(\\w+)|(\\w+))\\s*[,)]" % function)
	for result in call.search_all(code):
		var group := result.get_string(1)
		if group == "" and result.get_string(2) != "":
			group = class_constants.get(result.get_string(2), {}).get(result.get_string(3), "")
		elif group == "":
			group = own.get(result.get_string(4), "")
		if group != "":
			groups.append(group)
	return groups


## Constants with a text value in a script: const NAME := "x", &"x" or : StringName = &"x".
static func _constants_in(source: String) -> Dictionary:
	var constants := {}
	var declaration := RegEx.create_from_string("(?m)^\\s*const\\s+(\\w+)\\s*(?::\\s*\\w*\\s*)?=\\s*&?\"(\\w+)\"\\s*(?:#|$)")
	for result in declaration.search_all(source):
		constants[result.get_string(1)] = result.get_string(2)
	return constants


## Class name -> its text constants (see _constants_in).
func _class_constants() -> Dictionary:
	var constants := {}
	var classes := _class_files()
	for name: String in classes:
		constants[name] = _constants_in(FileAccess.get_file_as_string(classes[name]))
	return constants


## The source without comments, strings kept. A # inside a string is no comment.
static func _split_comments(source: String) -> String:
	var code := ""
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
			var start := i
			i += quote.length()
			while i < size and source.substr(i, quote.length()) != quote:
				i += 2 if source[i] == "\\" else 1
			i = mini(i + quote.length(), size)
			code += source.substr(start, i - start)
			continue
		code += c
		i += 1
	return code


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


func _foreign_names() -> Dictionary:
	var scenes := _scenes()
	var found := {}
	for file in _source_files():
		if file.ends_with(".gd"):
			found.merge(_foreign_names_in(file, FileAccess.get_file_as_string(file), scenes))
	return found


## Every scene outside tests/, parsed: res:// path -> see _scene_of.
func _scenes() -> Dictionary:
	var scenes := {}
	for file in _source_files():
		if file.ends_with(".tscn"):
			scenes[file] = _scene_of(FileAccess.get_file_as_string(file))
	return scenes


## The node names of a scene, the scripts it uses and the scenes it instantiates.
static func _scene_of(text: String) -> Dictionary:
	var names: PackedStringArray = []
	for result in RegEx.create_from_string("\\[node name=\"([^\"]+)\"").search_all(text):
		names.append(result.get_string(1))
	var scripts: PackedStringArray = []
	var instances: PackedStringArray = []
	for result in RegEx.create_from_string("\\[ext_resource type=\"(\\w+)\"[^\\]]*path=\"(res://[^\"]+)\"").search_all(text):
		if result.get_string(1) == "Script":
			scripts.append(result.get_string(2))
		elif result.get_string(1) == "PackedScene":
			instances.append(result.get_string(2))
	return {"names": names, "scripts": scripts, "instances": instances}


## A scene that puts a playable level together; its node names are rooms and
## places. Demos and the look test are levels too, but small ones of their own.
static func is_level_scene(path: String) -> bool:
	return LEVEL_FOLDERS.any(func(folder: String) -> bool: return path.begins_with(folder)) \
			and path.ends_with(".tscn") and not path.ends_with("_demo.tscn")


## Node names that only a level scene has (rooms and places), used by a file
## below the level layer. Its own: the scenes that have it as script, the scenes it loads
## itself, everything those instantiate, and the names it gives nodes itself.
func _foreign_names_in(file: String, source: String, scenes: Dictionary) -> Dictionary:
	var found := {}
	if layer_of(file) >= LEVELS:
		return found
	var parts := _split(source)
	var own_scenes: PackedStringArray = []
	for scene: String in scenes:
		if file in scenes[scene].scripts:
			own_scenes.append(scene)
	for literal: String in parts.literals:
		if literal.begins_with("res://") and scenes.has(literal):
			own_scenes.append(literal)
	var own := {}
	var i := 0
	while i < own_scenes.size():
		var scene: Dictionary = scenes.get(own_scenes[i], {})
		for name: String in scene.get("names", []):
			own[name] = true
		for instance: String in scene.get("instances", []):
			if not instance in own_scenes:
				own_scenes.append(instance)
		i += 1
	for result in RegEx.create_from_string("\\bname\\s*=\\s*\"([^\"]+)\"").search_all(source):
		own[result.get_string(1)] = true
	# A name a building block has too (Chair, Body) may well mean that block.
	var shared := {}
	for scene: String in scenes:
		if layer_of(scene) < LEVELS:
			for name: String in scenes[scene].names:
				shared[name] = true
	var foreign := {}
	for scene: String in scenes:
		if not is_level_scene(scene):
			continue
		for name: String in scenes[scene].names:
			if not own.has(name) and not shared.has(name):
				foreign[name] = true
	var paths: PackedStringArray = []
	for literal: String in parts.literals:
		paths.append(literal)
	for result in RegEx.create_from_string("\\$([\\w/]+)").search_all(parts.code):
		paths.append(result.get_string(1))
	var node_path := RegEx.create_from_string("^[A-Z]\\w*$")
	for path in paths:
		if path.contains(" ") or path.begins_with("res://"):
			continue
		for segment in path.split("/", false):
			if node_path.search(segment) != null and foreign.has(segment):
				found["%s: %s" % [file, segment]] = "%s uses %s, a node of someone else's scene; let it say what it is (a group)" % [file, segment]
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
