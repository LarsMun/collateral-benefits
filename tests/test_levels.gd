extends TestCase
## The goal per assignment: targets, witnesses, payment and the lift.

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


func test_three_dossiers_point_to_three_people() -> void:
	await _start(2)
	var assignment := _round.assignment
	check_equal(assignment.dossiers.size(), 3, "three dossiers")
	var profiles: Array[StaffProfile] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		profiles.append(person.profile)
	for i in 3:
		check(assignment.targets.find(assignment.targets[i]) == i, "each a different one")
		check(Dossier.matching(assignment.dossiers[i].clues, profiles) == [assignment.targets[i]], "exactly one person")
	var first := assignment.dossier
	_kill(first.target.person)
	check(assignment.dossier != first, "the next dossier is on top")
	check_equal(assignment.remaining(), 2, "two left")
	check(not _round.is_won, "not done yet")


func test_lift_only_when_everyone_on_the_list_is_gone() -> void:
	await _start(2)
	var exit: LiftExit = _level.get_node("LiftExit")
	check(not exit.can_be_done_by(_player), "closed")
	check_equal(exit.blocked_reason(_player), Texts.one("BLOCKED_TARGETS", {"count": 3}), "with the reason")
	_player.global_position = LiftExit.PLACE * Vector3(1, 0, 1) + Vector3(0, 0.05, 0.7)
	await steps(5)
	check(_player.pencil.prompt.contains(Texts.one("ACTION_LEAVE")), "prompt at the lift: " + _player.pencil.prompt)
	for target in _round.assignment.targets:
		_kill(target.person)
	check(_round.is_won and not _round.is_over, "done, but still inside")
	check(exit.perform(_player), "open")
	check(await until(func() -> bool: return _level.get_node("Hud/EndScreen").visible, 5.0), "formulier")
	check_equal(Career.money, 3 * 1250, "uitbetaald")


func test_assignment_three_is_everyone() -> void:
	await _start(3)
	check(_round.assignment.is_everyone(), "everyone")
	check_equal(_round.assignment.targets.size(), 13, "the whole staff")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		_kill(person)
	check(_round.is_won, "klaar")
	check_equal(_round.vacancies(), 0, "nobody is extra")


func test_witness_voids_the_bonus() -> void:
	await _start(1)
	_kill(_round.assignment.dossier.target.person)
	var extra := _others()
	_kill(extra[0])
	_kill(extra[1])
	check_equal(_round.earnings(), 1250 + 500, "two extra")
	Watcher.of(extra[2]).remember_player()
	check_equal(_round.witnesses(), [extra[2]] as Array[Person], "one witness")
	check_equal(_round.earnings(), 1250, "only the target still counts")
	extra[2].knock_out(30.0)
	check_equal(_round.earnings(), 1250, "unconscious does not help")
	_kill(extra[2])
	check_equal(_round.earnings(), 1250 + 750, "witness gone, everything back")


func test_who_sees_is_witness_and_who_is_calmed_is_not() -> void:
	await _start(1)
	for person: Person in get_tree().get_nodes_in_group("staff"):
		person.process_mode = Node.PROCESS_MODE_DISABLED
	var witness := _others()[0]
	var watcher := Watcher.of(witness) as Witness
	_player.global_position = witness.global_position - witness.global_basis.z * 1.2
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(watcher.saw_player, "saw it happen")
	watcher.state = Witness.State.STARTLED
	check(watcher.calm(_player), "can be calmed")
	check(not watcher.saw_player, "and then no longer a witness")


func test_dying_after_the_targets_still_fails() -> void:
	await _start(1)
	_kill(_round.assignment.dossier.target.person)
	check(not _player.is_untouchable, "still vulnerable")
	_player.health.take_damage(INF, &"baton")
	check(_round.is_over, "round over")
	check_equal(Career.money, 0, "no money")


func test_open_dossier_keeps_up() -> void:
	await _start(3)
	var clipboard: Clipboard = _level.get_node("Clipboard")
	clipboard.open()
	await steps(2)
	var line := clipboard.get_node("Board/Pages/Dossier/Empty") as Label
	var before := line.text
	_kill(_round.assignment.targets[0].person)
	await steps(3)
	check(line.text != before, "aantal telt meteen af: %s" % line.text)
	check_equal(line.text, Texts.one("CLIPBOARD_EVERYONE", {"count": _round.assignment.remaining()}), "matches")
	await _start(2)
	clipboard = _level.get_node("Clipboard")
	clipboard.open()
	await steps(2)
	var shown: Dossier = clipboard._shown_dossier
	_kill(shown.target.person)
	await steps(3)
	check_equal(clipboard._shown_dossier, shown, "the sheet stays")
	check_equal((clipboard._dossier_page as DossierPage)._stamp_text.text, Texts.one("END_STAMP_CLOSED"), "with stamp")
	clipboard.close()
	clipboard.open()
	check(clipboard._shown_dossier != shown, "then the next one")


func test_clipboard_pages() -> void:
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
	check_equal([Career.level, Career.money], [1, 150], "after the last the first again, with the money")
	Career.level = 1
	Career.money = 0
