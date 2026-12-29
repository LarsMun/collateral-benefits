class_name Career
extends RefCounted
## How far the player is and what he has earned. Saved after every completed
## round, so that next time he continues where he left off.

## Number of targets per assignment. EVERYONE is the whole staff.
const EVERYONE := 0
const TARGETS: Array[int] = [1, 3, EVERYONE]
const SAVE_PATH := "user://career.json"

## Counts from 1.
static var level: int = 1
static var money: int = 0
## Where the progress is stored. Empty means do not save: tests run without a
## window, and they must never touch the real file.
static var path: String = "" if DisplayServer.get_name() == "headless" else SAVE_PATH


static func _static_init() -> void:
	load_saved()


static func target_count() -> int:
	return TARGETS[clampi(level, 1, TARGETS.size()) - 1]


static func is_last() -> bool:
	return level >= TARGETS.size()


## Paid out and on to the next. After the last assignment it starts again at the first.
static func complete(earned: int) -> void:
	money += earned
	level = 1 if is_last() else level + 1
	save()


## Start over completely: first assignment, no money.
static func reset() -> void:
	level = 1
	money = 0
	save()


static func save() -> void:
	if path.is_empty():
		return
	# First a temporary file, then rename: if the game crashes in the middle of
	# writing, the previous state stays intact.
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"level": level, "money": money}))
	file.close()
	DirAccess.rename_absolute(temp, path)


## Reads the saved progress. If the file is missing or invalid, the player
## simply starts over, without an error.
static func load_saved() -> void:
	level = 1
	money = 0
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	var saved_level: Variant = data.get("level")
	var saved_money: Variant = data.get("money")
	if not _is_whole(saved_level) or not _is_whole(saved_money):
		return
	if int(saved_level) < 1 or int(saved_level) > TARGETS.size() or int(saved_money) < 0:
		return
	level = int(saved_level)
	money = int(saved_money)


static func _is_whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value))


## Amount in the player's language: €1,500 or €1.500.
static func euros(amount: int) -> String:
	var digits := str(absi(amount))
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += "." if TranslationServer.get_locale().begins_with("nl") else ","
		result += digits[i]
	return "€" + result
