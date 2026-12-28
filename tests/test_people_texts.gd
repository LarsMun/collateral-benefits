extends TestCase
## Elke code in de code bestaat, en elke oorzaak
## heeft een melding.

const FOLDERS: Array[String] = ["core", "people", "dossier", "security/witness", "player/toolkit", "ui", "office"]
const CAUSES: Array[StringName] = [&"office_chair", &"computer", &"electrocution", &"coffee", &"cake",
		&"pencil", &"window", &"copier", &"suds"]


func test_elke_code_bestaat() -> void:
	var pattern := RegEx.create_from_string("\"([A-Z]+(?:_[A-Z0-9]+)+)\"")
	var found := 0
	for folder in FOLDERS:
		for path in _files("res://" + folder):
			for hit in pattern.search_all(FileAccess.get_file_as_string(path)):
				var key := hit.get_string(1)
				if key.begins_with("_"): # achtervoegsel, zoals _INFLECTED
					continue
				found += 1
				check(Texts.has(key) or Texts.count(key) > 0, "%s in %s bestaat niet" % [key, path])
	check(found > 150, "maar %d codes gevonden" % found)


func test_verbogen_kleuren() -> void:
	for palette: Dictionary in [Appearance.SUIT_COLORS, Appearance.CASUAL_COLORS, Appearance.SHIRT_COLORS,
			Appearance.TIE_COLORS, Appearance.TROUSER_COLORS, Appearance.HAIR_COLORS]:
		for key: String in palette.values():
			check(Texts.has(key + "_INFLECTED"), key + " heeft een verbogen vorm")


func test_meldingen_per_oorzaak() -> void:
	for language: String in ["en", "nl"]:
		TranslationServer.set_locale(language)
		for cause in CAUSES:
			var key := "REPORT_" + String(cause).to_upper()
			check(Texts.count(key) >= 5, key + " heeft genoeg meldingen")
			check(cause == &"suds" or Texts.has("METHOD_" + String(cause).to_upper()), key + " heeft een naam op het formulier")
			for text in Texts.all(key, {"name": "J. Bakker"}):
				check(not text.contains("{"), "plekhouder ingevuld: " + text)
		check(OfficeRound.report(&"onbekend", "J. Bakker").begins_with("J. Bakker"), "onbekende oorzaak kan ook")
		check(not OfficeRound.method(&"onbekend").contains("_"), "en heeft een naam")
	TranslationServer.set_locale("en")


func test_elk_wapen_heeft_teksten() -> void:
	for kind: ThrownItem.Kind in ThrownItem.Kind.values():
		var code := String(Weapon.STATS[kind][0]).to_upper()
		check(Texts.has("METHOD_" + code) and Texts.has("ACTION_TAKE_" + code) and Texts.count("REPORT_" + code) >= 2, code)


func _files(folder: String) -> Array[String]:
	var result: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "tscn"]:
			result.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		result.append_array(_files(folder.path_join(name)))
	return result
