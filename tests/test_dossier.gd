extends TestCase
## Dossier, pagina en opdracht.

const PAGE := preload("res://dossier/dossier_page.tscn")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Tien medewerkers met een bewaker en een schoonmaker erbij.
func _group(rng: RandomNumberGenerator, count: int = 10) -> Array[StaffProfile]:
	var result: Array[StaffProfile] = []
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, count)
	looks.append(Appearance.random(rng, Appearance.Role.CLEANER))
	looks.append(Appearance.random(rng, Appearance.Role.GUARD))
	for i in looks.size():
		var profile := StaffProfile.new()
		profile.display_name = "Persoon %d" % i
		profile.title = "junior synergiecoördinator"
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


func test_altijd_precies_een_persoon() -> void:
	var spots := _add_spots()
	var giveaways := 0
	var last_resorts := 0
	for i in 300:
		var rng := _rng(i + 1)
		var profiles := _group(rng)
		# De helft zonder gegevens over werkplekken.
		var dossier := Dossier.create(profiles, rng, spots if i % 2 else [])
		check(Dossier.matching(dossier.clues, profiles) == [dossier.target], "groep %d: niet precies het doelwit" % i)
		check(dossier.target.job == StaffProfile.Job.EMPLOYEE, "groep %d: doelwit is geen medewerker" % i)
		check(dossier.clues.size() in [3, 4], "groep %d: %d aanwijzingen" % [i, dossier.clues.size()])
		var kinds := dossier.clues.map(func(clue: Clue) -> int: return clue.kind)
		if dossier.target.personality != StaffProfile.Personality.NONE:
			check(kinds.has(Clue.Kind.BEHAVIOUR), "groep %d: geen gedrag" % i)
		for clue in dossier.clues:
			giveaways += int(Dossier.matching([clue], profiles).size() == 1)
			last_resorts += int(clue.kind in [Clue.Kind.TITLE, Clue.Kind.NAME])
		_check_texts(dossier)
	check_equal(giveaways, 0, "aanwijzingen die het alleen al verraden")
	check_equal(last_resorts, 0, "functie of naam was nergens nodig")


func _check_texts(dossier: Dossier) -> void:
	var texts: Array = [dossier.number, dossier.department, dossier.redacted_title, dossier.reason,
			dossier.outcome, dossier.closing, dossier.stamp]
	texts.append_array(dossier.clues.map(func(clue: Clue) -> String: return clue.text))
	for text: String in texts:
		check(not text.strip_edges().is_empty(), "lege tekst")
		check(not (text.contains("{") or text.contains("}") or text.contains("%s")), "plekhouder in: " + text)
		check(not text.contains(dossier.target.display_name), "naam verraden in: " + text)


func test_dezelfde_seed_geeft_hetzelfde_dossier() -> void:
	var profiles := _group(_rng(5))
	var first := Dossier.create(profiles, _rng(9))
	var second := Dossier.create(profiles, _rng(9))
	check(first.target == second.target and first.reason == second.reason, "zelfde doelwit en reden")
	check_equal(first.clues.map(func(clue: Clue) -> String: return clue.text),
			second.clues.map(func(clue: Clue) -> String: return clue.text), "zelfde aanwijzingen")


func test_iedereen_kan_doelwit_zijn() -> void:
	var profiles := _group(_rng(3))
	var seen := {}
	for i in 100:
		seen[Dossier.create(profiles, _rng(i)).target] = true
	check(seen.size() >= 6, "maar %d verschillende doelwitten" % seen.size())


func test_terugval_bij_dubbelgangers() -> void:
	var profiles := _group(_rng(1), 4)
	for profile in profiles.slice(0, 4):
		profile.appearance = profiles[0].appearance
		profile.personality = StaffProfile.Personality.COFFEE
	profiles[0].title = "hoofd bijlagen"
	profiles[1].title = "manager vooroverleg"
	for i in 20:
		var dossier := Dossier.create(profiles, _rng(i))
		check(Dossier.matching(dossier.clues, profiles) == [dossier.target], "toch precies een")
		var uses_name := dossier.clues.any(func(clue: Clue) -> bool: return clue.kind == Clue.Kind.NAME)
		check_equal(uses_name, profiles.find(dossier.target) >= 2, "naam alleen als de functie niet genoeg is")
	var alone: Array[StaffProfile] = [profiles[0]]
	check(Dossier.create(alone, _rng(1)).target == profiles[0], "een enkele medewerker")
	var bare: Array[StaffProfile] = [StaffProfile.new(), StaffProfile.new()]
	var empty := Dossier.create(bare, _rng(1))
	check(Dossier.matching(empty.clues, bare) == [empty.target], "ook zonder uiterlijk en functie")


func test_werkplek_klopt() -> void:
	var spots := _add_spots()
	var options := Dossier._workplace_clues(&"Desk2", _rng(1), spots)
	check_equal(options.size(), 1, "aanwijzing over de werkplek")
	check(options[0].text in DossierTexts.WINDOW, "Desk2 is bij het raam")
	check(Dossier._workplace_clues(&"Desk9", _rng(1), spots)[0].text in DossierTexts.NO_WINDOW, "Desk9 niet")
	check(Dossier._workplace_clues(&"Onbekend", _rng(1), spots).is_empty(), "onbekend bureau: niets zeggen")


func test_genoeg_variatie() -> void:
	check(DossierTexts.REASONS.size() >= 12, "minstens twaalf redenen")
	var constants: Dictionary = (DossierTexts as Script).get_script_constant_map()
	for id: String in constants:
		var lists: Array = constants[id].values() if constants[id] is Dictionary else [constants[id]]
		for list: Array in lists:
			check(list.size() >= 3, "te weinig formuleringen: " + id)
			for text: String in list:
				check(not text.contains("\u2014") and not text.contains("\u2013"), "gedachtestreepje in: " + text)


func test_functie_deels_zwart() -> void:
	check_equal(Dossier.redact("junior manager"), "junior █████er", "langste woord grotendeels zwart")
	check(not Dossier.redact("").is_empty(), "ook zonder functie staat er iets")


## Op de kleinste maat en groot moet elk dossier op het papier passen.
func test_pagina_past() -> void:
	var page: DossierPage = PAGE.instantiate()
	stage.add_child(page)
	var column: Control = page.get_node("Margin")
	for extent: Vector2 in [Vector2(420, 560), Vector2(1050, 1400)]:
		page.size = extent
		for i in 40:
			var rng := _rng(i + 1)
			page.show_dossier(Dossier.create(_group(rng), rng))
			await steps(16)
			check(page._shrink > 0.85, "dossier %d is klein gedrukt: %.2f" % [i, page._shrink])
			check(column.get_combined_minimum_size().y <= extent.y,
					"dossier %d is %d hoog op %s" % [i, column.get_combined_minimum_size().y, extent])


func test_pagina_past_ook_na_verbergen() -> void:
	var page: DossierPage = PAGE.instantiate()
	page.size = Vector2(420, 560)
	page.hide()
	stage.add_child(page)
	var rng := _rng(36)
	var dossier := Dossier.create(_group(rng), rng)
	# Veel te veel aanwijzingen, zoals bij een noodgreep.
	dossier.clues.append_array(dossier.clues.duplicate())
	page.show_dossier(dossier)
	await steps(5)
	page.show()
	await steps(20)
	check(page._shrink < 1.0, "de letters zijn kleiner gemaakt")
	check((page.get_node("Margin") as Control).get_combined_minimum_size().y <= 560.0, "en dan past het")


func test_opdracht_telt() -> void:
	add_floor()
	var assignment := Assignment.new()
	assignment.random_seed = 4
	stage.add_child(assignment)
	var chosen: Array[StaffProfile] = []
	var on_chosen := func(target: StaffProfile) -> void: chosen.append(target)
	Events.target_chosen.connect(on_chosen)
	var hits: Array[StringName] = []
	var mistakes: Array[Person] = []
	assignment.target_eliminated.connect(func(cause: StringName) -> void: hits.append(cause))
	assignment.bystander_died.connect(func(person: Person, _cause: StringName) -> void: mistakes.append(person))

	var profiles := _group(_rng(2), 3)
	for i in profiles.size():
		var person: Person = preload("res://people/person.tscn").instantiate()
		person.profile = profiles[i]
		person.appearance = profiles[i].appearance
		person.position = Vector3(i * 2, 0, 0)
		profiles[i].person = person
		stage.add_child(person)
	Events.staff_ready.emit(profiles)
	Events.target_chosen.disconnect(on_chosen)

	check(get_tree().get_first_node_in_group("assignment") == assignment, "te vinden via de groep")
	check(chosen == [assignment.dossier.target], "doelwit gemeld")
	var target := assignment.dossier.target.person
	for profile in profiles:
		if profile.person != target:
			profile.person.health.take_damage(INF, &"koffie")
			break
	check_equal(mistakes.size(), 1, "een omstander")
	check_equal(assignment.bystanders.size(), 1, "naam bewaard")
	check(not assignment.is_target_dead and hits.is_empty(), "doelwit leeft nog")
	target.health.take_damage(INF, &"printer")
	Events.person_died.emit(target, &"printer")
	check(assignment.is_target_dead, "doelwit dood")
	check_equal(hits, [&"printer"] as Array[StringName], "precies een keer gemeld")
	check_equal(mistakes.size(), 1, "nog steeds een omstander")
