extends TestCase
## De drie stappen van de bureaustoel: plan, klembord, voorwaarden en score.

const LEVEL := preload("res://office/play_office.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")

var _state: Dictionary[StringName, bool] = {}


func _plan() -> AccidentPlan:
	_state = {&"a": false, &"b": false, &"c": false}
	var steps: Array[PlanStep] = []
	for id: StringName in _state:
		var hints: Array[String] = ["Hint %s" % id]
		steps.append(PlanStep.new(id, "Notitie %s" % id, hints, "Klaar %s" % id,
				func() -> bool: return _state[id]))
	var plan := AccidentPlan.new(&"office_chair", steps)
	stage.add_child(plan)
	return plan


func _hinted(plan: AccidentPlan) -> int:
	return plan.steps.filter(func(step: PlanStep) -> bool: return step.is_hinted).size()


func test_stappen_in_elke_volgorde() -> void:
	for order: Array in [[&"a", &"b", &"c"], [&"a", &"c", &"b"], [&"b", &"a", &"c"],
			[&"b", &"c", &"a"], [&"c", &"a", &"b"], [&"c", &"b", &"a"]]:
		var plan := _plan()
		var seen: Array[StringName] = []
		var finished := [0]
		plan.step_completed.connect(func(step: PlanStep) -> void: seen.append(step.id))
		plan.completed.connect(func() -> void: finished[0] += 1)
		check(plan.step(&"a").is_hinted and _hinted(plan) == 1, "begint met de hint van stap 1")
		for i in 3:
			_state[order[i]] = true
			await steps(20)
			check_equal(plan.done_count(), i + 1, "voltooid bij %s" % [order])
			check_equal(finished[0], int(i == 2), "pas klaar na drie")
			_state[order[i]] = false # vervalt weer, maar blijft staan
			check_equal(plan.steps.filter(func(step: PlanStep) -> bool:
				return step.is_hinted or step.is_done).size(), 2 if i == 0 and order[0] == &"a" else 3, "hint schuift door bij %s" % [order])
		check_equal(seen, Array(order, TYPE_STRING_NAME, &"", null), "signals op volgorde")
		plan.free()


func test_blad_toont_de_stappen() -> void:
	var plan := _plan()
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	stage.add_child(clipboard)
	clipboard.open()
	(clipboard.get_node("Board/Tabs/Plan") as Button).pressed.emit()
	var sheet: PlanSheet = clipboard.get_node("Board/Pages/Plan")
	check(sheet.is_visible_in_tree(), "blad in beeld")
	check_equal(sheet.rows().map(func(row: PlanRow) -> String: return row.text()), ["Hint: Hint a", "", ""], "begin")
	_state[&"b"] = true
	await steps(20)
	check_equal(sheet.rows().map(func(row: PlanRow) -> String: return row.text()),
			["Hint: Hint a", "Notitie b", "Hint: Hint c"], "ververst terwijl hij open ligt")
	check_equal(plan.done_count(), 1, "één klaar")


func test_hints() -> void:
	for key: String in ["TOOL", "PART", "OPPORTUNITY"]:
		check_equal(Texts.count("PLAN_CHAIR_%s_HINT" % key), 3, "drie hints per stap")


# --- In de ronde ---

func _start(staff_seed: int = 11) -> OfficeRound:
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	var game: OfficeRound = level.get_node("Round")
	await until(func() -> bool: return game.plan != null, 10.0)
	await steps(30)
	return game


func test_stoel_kan_pas_na_drie_stappen() -> void:
	var game := await _start()
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var desk: Workstation = get_tree().get_first_node_in_group("workstations")
	var sabotage: ChairSabotage = desk.get_node("ChairAccident/Sabotage")
	check_equal(game.plan.done_count(), 0, "nog niets gedaan")
	check_equal(sabotage.blocked_reason(player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"wrench")}), "sleutel")
	Items.of(player).add(&"wrench")
	check_equal(sabotage.blocked_reason(player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"gas_spring")}), "gasveer")
	Items.of(player).add(&"gas_spring")
	check_equal(sabotage.blocked_reason(player), Texts.one("BLOCKED_COLLEAGUES"), "collega's")
	await steps(20)
	check_equal(game.plan.done_count(), 2, "twee stappen")

	# De prompt zegt het ook.
	player.global_position = sabotage.global_position + Vector3(0.9, 0, 0.3)
	desk.get_node("ComputerAccident/Sabotage").remove_from_group("sabotages")
	await until(func() -> bool: return player.pencil.prompt.contains(Texts.one("BLOCKED_COLLEAGUES")), 2.0)
	check_equal(player.pencil.prompt, "%s: %s" % [Texts.one("ACTION_CHAIR"), Texts.one("BLOCKED_COLLEAGUES")], "prompt")

	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	check(await until(func() -> bool: return sabotage.can_be_done_by(player), 20.0), "mogelijk na het alarm")
	await steps(20)
	check(game.plan.is_complete(), "alle stappen")
	check(sabotage.perform(player), "verwisseld")
	check(not Items.of(player).has(&"gas_spring") and Items.of(player).has(&"wrench"), "veer op, sleutel blijft")
	check_equal(game.plan.done_count(), 3, "blijft op het klembord staan")


func test_bewusteloos_en_verstopt_tellen_niet_mee() -> void:
	await _start()
	var desk: Workstation = get_tree().get_first_node_in_group("workstations")
	check(not ChairSabotage.is_deserted(desk), "vol")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		person.knock_out(60.0)
	check(ChairSabotage.is_deserted(desk), "iedereen slaapt")


func _score_for(cause: StringName) -> void:
	var game := await _start()
	game.assignment.dossier.target.person.health.take_damage(INF, cause)
	check(await until(func() -> bool: return game.is_over, 15.0), "ronde klaar")
	var is_chair := cause == &"office_chair"
	check_equal(game.score(), 1000 if is_chair else 500, "punten voor %s" % cause)
	var body: String = game.get_parent().get_node("Hud/EndScreen/Center/Form/Margin/Lines/Body").text
	check(body.contains(Texts.one("END_STEPS", {"done": 0, "total": 3})), "stappen op het formulier")
	check_equal(body.contains(Texts.one("END_OFF_PLAN")), not is_chair, "afwijking op het formulier")


func test_score_volgens_plan() -> void:
	await _score_for(&"office_chair")


func test_score_op_een_andere_manier() -> void:
	await _score_for(&"computer")
