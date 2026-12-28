extends TestCase
## Het doel per opdracht: doelwitten, getuigen, betaling en de lift.

const LEVEL := preload("res://office/play_office.tscn")

var _round: OfficeRound
var _level: Node3D
var _player: Consultant


func _start(number: int) -> void:
	for child in stage.get_children():
		child.free()
	Career.level = number
	Career.money = 0
	_level = LEVEL.instantiate()
	(_level.get_node("Staff") as StaffSpawner).staff_seed = 11
	(_level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(_level)
	_round = _level.get_node("Round")
	await until(func() -> bool: return not _round.assignment.targets.is_empty(), 10.0)
	await steps(5)
	_player = get_tree().get_first_node_in_group("player")
	Career.level = 1


func _kill(person: Person, cause: StringName = &"computer") -> void:
	person.health.take_damage(INF, cause)


func _others() -> Array[Person]:
	var result: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if not person.health.is_dead and not _round.assignment.targets.has(person.profile):
			result.append(person)
	return result


func test_drie_dossiers_wijzen_drie_mensen_aan() -> void:
	await _start(2)
	var assignment := _round.assignment
	check_equal(assignment.dossiers.size(), 3, "drie dossiers")
	var profiles: Array[StaffProfile] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		profiles.append(person.profile)
	for i in 3:
		check(assignment.targets.find(assignment.targets[i]) == i, "elk een ander")
		check(Dossier.matching(assignment.dossiers[i].clues, profiles) == [assignment.targets[i]], "precies één persoon")
	var first := assignment.dossier
	_kill(first.target.person)
	check(assignment.dossier != first, "het volgende dossier ligt voor")
	check_equal(assignment.remaining(), 2, "nog twee")
	check(not _round.is_won, "nog niet klaar")


func test_lift_pas_als_iedereen_van_de_lijst_weg_is() -> void:
	await _start(2)
	var exit: LiftExit = _level.get_node("LiftExit")
	check(not exit.can_be_done_by(_player), "dicht")
	check_equal(exit.blocked_reason(_player), Texts.one("BLOCKED_TARGETS", {"count": 3}), "met de reden erbij")
	_player.global_position = LiftExit.PLACE * Vector3(1, 0, 1) + Vector3(0, 0.05, 0.7)
	await steps(5)
	check(_player.pencil.prompt.contains(Texts.one("ACTION_LEAVE")), "prompt bij de lift: " + _player.pencil.prompt)
	for target in _round.assignment.targets:
		_kill(target.person)
	check(_round.is_won and not _round.is_over, "klaar, maar nog binnen")
	check(exit.perform(_player), "open")
	check(await until(func() -> bool: return _level.get_node("Hud/EndScreen").visible, 5.0), "formulier")
	check_equal(Career.money, 3 * 1250, "uitbetaald")


func test_opdracht_drie_is_iedereen() -> void:
	await _start(3)
	check(_round.assignment.is_everyone(), "iedereen")
	check_equal(_round.assignment.targets.size(), 13, "het hele personeel")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		_kill(person)
	check(_round.is_won, "klaar")
	check_equal(_round.vacancies(), 0, "niemand is extra")


func test_getuige_laat_de_bonus_vervallen() -> void:
	await _start(1)
	_kill(_round.assignment.dossier.target.person)
	var extra := _others()
	_kill(extra[0])
	_kill(extra[1])
	check_equal(_round.earnings(), 1250 + 500, "twee extra")
	Watcher.of(extra[2]).remember_player()
	check_equal(_round.witnesses(), [extra[2]] as Array[Person], "één getuige")
	check_equal(_round.earnings(), 1250, "alleen het doelwit telt nog")
	extra[2].knock_out(30.0)
	check_equal(_round.earnings(), 1250, "bewusteloos helpt niet")
	_kill(extra[2])
	check_equal(_round.earnings(), 1250 + 750, "getuige weg, alles terug")


func test_wie_iets_ziet_is_getuige_en_wie_gesust_is_niet() -> void:
	await _start(1)
	for person: Person in get_tree().get_nodes_in_group("staff"):
		person.process_mode = Node.PROCESS_MODE_DISABLED
	var witness := _others()[0]
	var watcher := Watcher.of(witness) as Witness
	_player.global_position = witness.global_position - witness.global_basis.z * 1.2
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(watcher.saw_player, "zag het gebeuren")
	watcher.state = Witness.State.STARTLED
	check(watcher.calm(_player), "te sussen")
	check(not watcher.saw_player, "en dan geen getuige meer")


func test_dood_na_de_doelwitten_is_alsnog_mislukt() -> void:
	await _start(1)
	_kill(_round.assignment.dossier.target.person)
	check(not _player.is_untouchable, "nog kwetsbaar")
	_player.health.take_damage(INF, &"baton")
	check(_round.is_over, "ronde voorbij")
	check_equal(Career.money, 0, "geen geld")


func test_open_dossier_loopt_mee() -> void:
	await _start(3)
	var clipboard: Clipboard = _level.get_node("Clipboard")
	clipboard.open()
	await steps(2)
	var line := clipboard.get_node("Board/Pages/Dossier/Empty") as Label
	var before := line.text
	_kill(_round.assignment.targets[0].person)
	await steps(3)
	check(line.text != before, "aantal telt meteen af: %s" % line.text)
	check_equal(line.text, Texts.one("CLIPBOARD_EVERYONE", {"count": _round.assignment.remaining()}), "klopt")
	await _start(2)
	clipboard = _level.get_node("Clipboard")
	clipboard.open()
	await steps(2)
	var shown: Dossier = clipboard._shown_dossier
	_kill(shown.target.person)
	await steps(3)
	check_equal(clipboard._shown_dossier, shown, "het blad blijft liggen")
	check_equal((clipboard._dossier_page as DossierPage)._stamp_text.text, Texts.one("END_STAMP_CLOSED"), "met stempel")
	clipboard.close()
	clipboard.open()
	check(clipboard._shown_dossier != shown, "daarna het volgende")


func test_klembord_bladert() -> void:
	await _start(2)
	var clipboard: Clipboard = _level.get_node("Clipboard")
	clipboard.open()
	await steps(5)
	var first: Variant = clipboard._shown_dossier
	clipboard.turn_dossier(1)
	check(clipboard._shown_dossier != first, "volgende")
	clipboard.turn_dossier(2)
	check(clipboard._shown_dossier == first, "rond")


func test_bedragen() -> void:
	check_equal(Career.euros(1500), "€1,500", "Engels")
	TranslationServer.set_locale("nl")
	check_equal(Career.euros(12250), "€12.250", "Nederlands")
	TranslationServer.set_locale("en")
	Career.level = 3
	Career.money = 100
	Career.complete(50)
	check_equal([Career.level, Career.money], [1, 150], "na de laatste weer de eerste, met het geld")
	Career.level = 1
	Career.money = 0
