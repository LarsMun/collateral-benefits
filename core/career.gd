class_name Career
extends RefCounted
## Hoe ver de speler is en wat hij verdiend heeft. Na elke voltooide ronde
## bewaard, zodat hij de volgende keer verder gaat waar hij was.

## Aantal doelwitten per opdracht. EVERYONE is het hele personeel.
const EVERYONE := 0
const TARGETS: Array[int] = [1, 3, EVERYONE]
const SAVE_PATH := "user://career.json"

## Telt vanaf 1.
static var level: int = 1
static var money: int = 0
## Waar de voortgang staat. Leeg is niet bewaren: zonder venster draaien de
## tests, en die mogen nooit aan het echte bestand komen.
static var path: String = "" if DisplayServer.get_name() == "headless" else SAVE_PATH


static func _static_init() -> void:
	load_saved()


static func target_count() -> int:
	return TARGETS[clampi(level, 1, TARGETS.size()) - 1]


static func is_last() -> bool:
	return level >= TARGETS.size()


## Uitbetaald en door. Na de laatste opdracht begint het weer bij de eerste.
static func complete(earned: int) -> void:
	money += earned
	level = 1 if is_last() else level + 1
	save()


## Helemaal opnieuw: eerste opdracht, geen geld.
static func reset() -> void:
	level = 1
	money = 0
	save()


static func save() -> void:
	if path.is_empty():
		return
	# Eerst een tijdelijk bestand, dan hernoemen: valt het spel midden in het
	# schrijven uit, dan blijft de vorige stand heel.
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"level": level, "money": money}))
	file.close()
	DirAccess.rename_absolute(temp, path)


## Leest de bewaarde voortgang. Ontbreekt het bestand of klopt het niet, dan
## begint de speler gewoon opnieuw, zonder foutmelding.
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


## Bedrag in de taal van de speler: €1,500 of €1.500.
static func euros(amount: int) -> String:
	var digits := str(absi(amount))
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += "." if TranslationServer.get_locale().begins_with("nl") else ","
		result += digits[i]
	return "€" + result
