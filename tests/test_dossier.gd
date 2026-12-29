extends TestCase
## Dossier, page and assignment.

const PAGE := preload("res://dossier/dossier_page.tscn")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Ten employees with a guard and a cleaner as well.
func _group(rng: RandomNumberGenerator, count: int = 10) -> Array[StaffProfile]:
	var result: Array[StaffProfile] = []
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, count)
	looks.append(Appearance.random(rng, Appearance.Role.CLEANER))
	looks.append(Appearance.random(rng, Appearance.Role.GUARD))
	for i in looks.size():
		var profile := StaffProfile.new()
		profile.display_name = "Person %d" % i
		profile.title = "junior synergy coordinator"
		profile.appearance = looks[i]
		if i < count:
			profile.personality = rng.randi_range(0, 4) as StaffProfile.Personality
			profile.desk = "Desk%d" % (i + 1)
		else:
			profile.job = StaffProfile.Job.CLEANER if i == count else StaffProfile.Job.GUARD
		result.append(profile)
	return result


func _add_spots() -> Array:
	for i in 10:
		_add_spot("Desk%d" % (i + 1), Spot.Kind.DESK, Vector3(i * 2, 0, 0 if i % 2 else 3))
	_add_spot("Window1", Spot.Kind.WINDOW, Vector3(3, 0, -1))
	_add_spot("Window2", Spot.Kind.WINDOW, Vector3(11, 0, -1))
	return stage.get_children()


func _add_spot(spot_name: String, kind: Spot.Kind, place: Vector3) -> void:
	var spot := Spot.new()
	spot.name = spot_name
	spot.kind = kind
	spot.position = place
	stage.add_child(spot)


func test_always_exactly_one_person() -> void:
	var targets := _check_groups("en")
	check_equal(_check_groups("nl"), targets, "in every language the same target with the same clues")
	TranslationServer.set_locale("en")


func _check_groups(language: String) -> Array:
	TranslationServer.set_locale(language)
	for child in stage.get_children():
		child.free()
	var found := []
	var spots := _add_spots()
	var giveaways := 0
	var last_resorts := 0
	for i in 300:
		var rng := _rng(i + 1)
		var profiles := _group(rng)
		# Half without information about workstations.
		var dossier := Dossier.create(profiles, rng, spots if i % 2 else [])
		check(Dossier.matching(dossier.clues, profiles) == [dossier.target], "group %d: not exactly the target" % i)
		check(dossier.target.job == StaffProfile.Job.EMPLOYEE, "group %d: target is not an employee" % i)
		check(dossier.clues.size() in [3, 4], "group %d: %d clues" % [i, dossier.clues.size()])
		var kinds: Array = dossier.clues.map(func(clue: Clue) -> int: return clue.kind)
		if dossier.target.personality != StaffProfile.Personality.NONE:
			check(kinds.has(Clue.Kind.BEHAVIOUR), "group %d: no behaviour" % i)
		for clue in dossier.clues:
			giveaways += int(Dossier.matching([clue], profiles).size() == 1)
			last_resorts += int(clue.kind in [Clue.Kind.TITLE, Clue.Kind.NAME])
		_check_texts(dossier)
		found.append([profiles.find(dossier.target), kinds])
	check_equal(giveaways, 0, "clues that give it away on their own")
	check_equal(last_resorts, 0, "job or name was never needed")
	return found


func _check_texts(dossier: Dossier) -> void:
	var texts: Array = [dossier.number, dossier.department, dossier.redacted_title, dossier.reason,
			dossier.outcome, dossier.closing, dossier.stamp]
	texts.append_array(dossier.clues.map(func(clue: Clue) -> String: return clue.text))
	for text: String in texts:
		check(not text.strip_edges().is_empty(), "empty text")
		check(not (text.contains("{") or text.contains("}") or text.contains("%s")), "placeholder in: " + text)
		check(not text.contains(dossier.target.display_name), "name given away in: " + text)


func test_the_same_seed_gives_the_same_dossier() -> void:
	var profiles := _group(_rng(5))
	var first := Dossier.create(profiles, _rng(9))
	var second := Dossier.create(profiles, _rng(9))
	check(first.target == second.target and first.reason == second.reason, "same target and reason")
	check_equal(first.clues.map(func(clue: Clue) -> String: return clue.text),
			second.clues.map(func(clue: Clue) -> String: return clue.text), "same clues")


func test_anyone_can_be_target() -> void:
	var profiles := _group(_rng(3))
	var seen := {}
	for i in 100:
		seen[Dossier.create(profiles, _rng(i)).target] = true
	check(seen.size() >= 6, "only %d different targets" % seen.size())


func test_fallback_for_lookalikes() -> void:
	var profiles := _group(_rng(1), 4)
	for profile in profiles.slice(0, 4):
		profile.appearance = profiles[0].appearance
		profile.personality = StaffProfile.Personality.COFFEE
	profiles[0].title = "head of attachments"
	profiles[1].title = "pre-meeting manager"
	for i in 20:
		var dossier := Dossier.create(profiles, _rng(i))
		check(Dossier.matching(dossier.clues, profiles) == [dossier.target], "still exactly one")
		var uses_name := dossier.clues.any(func(clue: Clue) -> bool: return clue.kind == Clue.Kind.NAME)
		check_equal(uses_name, profiles.find(dossier.target) >= 2, "name only when the job is not enough")
	var alone: Array[StaffProfile] = [profiles[0]]
	check(Dossier.create(alone, _rng(1)).target == profiles[0], "a single employee")
	var bare: Array[StaffProfile] = [StaffProfile.new(), StaffProfile.new()]
	var empty := Dossier.create(bare, _rng(1))
	check(Dossier.matching(empty.clues, bare) == [empty.target], "also without appearance and job")


func test_workstation_is_right() -> void:
	var spots := _add_spots()
	var options := Dossier._workplace_clues(&"Desk2", _rng(1), spots)
	check_equal(options.size(), 1, "clue about the workstation")
	check(options[0].text in Texts.all("DOSSIER_WINDOW"), "Desk2 is by the window")
	check(Dossier._workplace_clues(&"Desk9", _rng(1), spots)[0].text in Texts.all("DOSSIER_NO_WINDOW"), "Desk9 is not")
	check(Dossier._workplace_clues(&"Unknown", _rng(1), spots).is_empty(), "unknown desk: say nothing")


func test_enough_variety() -> void:
	check(Texts.count("DOSSIER_REASON") >= 12, "at least twelve reasons")
	for key: String in ["DEPARTMENT", "CLOSING", "STAMP", "TOP_COLOR", "TOP_KIND", "HAIR", "BALD", "GLASSES",
			"NO_GLASSES", "BEARD", "MOUSTACHE", "TROUSERS", "SKIRT", "HEADSET", "TIE", "LANYARD", "COFFEE",
			"SMOKER", "TALKER", "PANICKER", "BREAKS", "UNREST", "WINDOW", "NO_WINDOW", "TITLE", "NAME"]:
		check(Texts.count("DOSSIER_" + key) >= 3, "too few phrasings: " + key)


## "Green" also covers light green, in every language.
func test_colors_taken_broadly() -> void:
	check(Dossier._same_color("COLOR_GREEN", "COLOR_LIGHT_GREEN"), "light green is green")
	check(not Dossier._same_color("COLOR_LIGHT_GREEN", "COLOR_GREEN"), "not the other way round")


func test_job_partly_blacked_out() -> void:
	check_equal(Dossier.redact("junior manager"), "junior █████er", "longest word mostly black")
	check(not Dossier.redact("").is_empty(), "something shows even without a job")
	for language: String in ["en", "nl"]:
		TranslationServer.set_locale(language)
		for title in Texts.all(StaffNames.TITLES):
			var hidden := Dossier.redact(title)
			check_equal(hidden.length(), title.length(), "same length: " + title)
			check(hidden.count(Dossier.REDACTED) >= 4, "enough black: " + hidden)
			check(not hidden.replace(Dossier.REDACTED, "").strip_edges().is_empty(), "something remains: " + hidden)
	TranslationServer.set_locale("en")


## At the smallest size and large, every dossier must fit on the paper in every language.
func test_page_fits() -> void:
	var page: DossierPage = PAGE.instantiate()
	stage.add_child(page)
	var column: Control = page.get_node("Margin")
	for language: String in ["en", "nl"]:
		TranslationServer.set_locale(language)
		var titles := Texts.all(StaffNames.TITLES)
		for extent: Vector2 in [Vector2(420, 560), Vector2(1050, 1400)]:
			page.size = extent
			for i in 40:
				var rng := _rng(i + 1)
				var dossier := Dossier.create(_group(rng), rng)
				dossier.redacted_title = Dossier.redact(titles[i % titles.size()])
				page.show_dossier(dossier)
				await steps(16)
				check(page._shrink > 0.85, "%s, dossier %d is printed small: %.2f" % [language, i, page._shrink])
				check(column.get_combined_minimum_size().y <= extent.y,
						"%s, dossier %d is %d high on %s" % [language, i, column.get_combined_minimum_size().y, extent])
	TranslationServer.set_locale("en")


func test_page_fits_after_hiding_too() -> void:
	var page: DossierPage = PAGE.instantiate()
	page.size = Vector2(420, 560)
	page.hide()
	stage.add_child(page)
	var rng := _rng(36)
	var dossier := Dossier.create(_group(rng), rng)
	# Far too many clues, as with an emergency measure.
	dossier.clues.append_array(dossier.clues.duplicate())
	page.show_dossier(dossier)
	await steps(5)
	page.show()
	await steps(20)
	check(page._shrink < 1.0, "the letters were made smaller")
	check((page.get_node("Margin") as Control).get_combined_minimum_size().y <= 560.0, "and then it fits")


func test_assignment_counts() -> void:
	add_floor()
	var assignment := Assignment.new()
	assignment.random_seed = 4
	stage.add_child(assignment)
	var chosen: Array[StaffProfile] = []
	var on_chosen := func(target: StaffProfile) -> void: chosen.append(target)
	PeopleEvents.target_chosen.connect(on_chosen)
	var hits: Array[StringName] = []
	var mistakes: Array[Person] = []
	assignment.target_eliminated.connect(func(_person: Person, cause: StringName) -> void: hits.append(cause))
	assignment.bystander_died.connect(func(person: Person, _cause: StringName) -> void: mistakes.append(person))

	var profiles := _group(_rng(2), 3)
	for i in profiles.size():
		var person: Person = preload("res://people/person.tscn").instantiate()
		person.profile = profiles[i]
		person.appearance = profiles[i].appearance
		person.position = Vector3(i * 2, 0, 0)
		profiles[i].person = person
		stage.add_child(person)
	PeopleEvents.staff_ready.emit(profiles)
	PeopleEvents.target_chosen.disconnect(on_chosen)

	check(get_tree().get_first_node_in_group("assignment") == assignment, "found via the group")
	check(chosen == [assignment.dossier.target], "target reported")
	var target := assignment.dossier.target.person
	for profile in profiles:
		if profile.person != target:
			profile.person.health.take_damage(INF, &"coffee")
			break
	check_equal(mistakes.size(), 1, "one bystander")
	check_equal(assignment.bystanders.size(), 1, "name kept")
	check(not assignment.is_target_dead and hits.is_empty(), "target still alive")
	target.health.take_damage(INF, &"printer")
	PeopleEvents.person_died.emit(target, &"printer")
	check(assignment.is_target_dead, "target dead")
	check_equal(hits, [&"printer"] as Array[StringName], "reported exactly once")
	check_equal(mistakes.size(), 1, "still one bystander")
