extends TestCase
## Every text exists in both languages, with the same placeholders.

const FILES := ["menu", "people", "office"]


func test_both_languages_complete() -> void:
	var holders := RegEx.create_from_string("\\{\\w+\\}")
	var seen: Dictionary[String, bool] = {}
	for name in FILES:
		var file := FileAccess.open("res://text/%s.csv" % name, FileAccess.READ)
		check_equal(",".join(file.get_csv_line()), "keys,en,nl", name)
		while not file.eof_reached():
			var row := file.get_csv_line()
			if row.size() == 1 and row[0].is_empty():
				continue
			check_equal(row.size(), 3, "%s: three columns at %s" % [name, row[0]])
			if row.size() != 3:
				continue
			check(not seen.has(row[0]), "%s is in there twice" % row[0])
			seen[row[0]] = true
			check(not row[1].is_empty() and not row[2].is_empty(), "%s is filled in both languages" % row[0])
			var sorted := func(text: String) -> Array:
				var found := holders.search_all(text).map(func(hit: RegExMatch) -> String: return hit.get_string())
				found.sort()
				return found
			check_equal(sorted.call(row[1]), sorted.call(row[2]), "%s: same placeholders" % row[0])


func test_switch_language() -> void:
	check_equal(Texts.one("MENU_CONTINUE"), "Back to work", "English by default")
	TranslationServer.set_locale("nl")
	check_equal(Texts.one("MENU_CONTINUE"), "Weer aan het werk", "Dutch")
	TranslationServer.set_locale("en")
