extends TestCase
## The three steps of the office chair: plan, clipboard, conditions and score.

const LEVEL := preload("res://office/play_office.tscn")
const CLIPBOARD := preload("res://ui/clipboard/clipboard.tscn")

var _state: Dictionary[StringName, bool] = {}


func _plan() -> AccidentPlan:
	_state = {&"a": false, &"b": false, &"c": false}
	var steps: Array[PlanStep] = []
	for id: StringName in _state:
		var hints: Array[String] = ["Hint %s" % id]
		steps.append(PlanStep.new(id, "Note %s" % id, hints, "Done %s" % id,
				func() -> bool: return _state[id]))
	var plan := AccidentPlan.new(&"office_chair", steps)
	stage.add_child(plan)
	return plan


func _hinted(plan: AccidentPlan) -> int:
	return plan.steps.filter(func(step: PlanStep) -> bool: return step.is_hinted).size()


func test_steps_in_any_order() -> void:
	for order: Array in [[&"a", &"b", &"c"], [&"a", &"c", &"b"], [&"b", &"a", &"c"],
			[&"b", &"c", &"a"], [&"c", &"a", &"b"], [&"c", &"b", &"a"]]:
		var plan := _plan()
		var seen: Array[StringName] = []
		var finished := [0]
		plan.step_completed.connect(func(step: PlanStep) -> void: seen.append(step.id))
		plan.completed.connect(func() -> void: finished[0] += 1)
		check(plan.step(&"a").is_hinted and _hinted(plan) == 1, "starts with the hint of step 1")
		for i in 3:
			_state[order[i]] = true
			await steps(20)
			check_equal(plan.done_count(), i + 1, "completed at %s" % [order])
			check_equal(finished[0], int(i == 2), "only done after three")
			_state[order[i]] = false # lapses again, but stays
			check_equal(plan.steps.filter(func(step: PlanStep) -> bool:
				return step.is_hinted or step.is_done).size(), 2 if i == 0 and order[0] == &"a" else 3, "hint moves on at %s" % [order])
		check_equal(seen, Array(order, TYPE_STRING_NAME, &"", null), "signals in order")
		plan.free()


func test_sheet_shows_the_steps() -> void:
	var plan := _plan()
	var clipboard: Clipboard = CLIPBOARD.instantiate()
	stage.add_child(clipboard)
	clipboard.open()
	(clipboard.get_node("Board/Tabs/Plan") as Button).pressed.emit()
	var sheet: PlanSheet = clipboard.get_node("Board/Pages/Plan")
	check(sheet.is_visible_in_tree(), "sheet in view")
	check_equal(sheet.rows().map(func(row: PlanRow) -> String: return row.text()), ["Hint: Hint a", "", ""], "begin")
	_state[&"b"] = true
	await steps(20)
	check_equal(sheet.rows().map(func(row: PlanRow) -> String: return row.text()),
			["Hint: Hint a", "Note b", "Hint: Hint c"], "refreshes while it is open")
	check_equal(plan.done_count(), 1, "one done")


func test_hints() -> void:
	for key: String in ["TOOL", "PART", "OPPORTUNITY"]:
		check_equal(Texts.count("PLAN_CHAIR_%s_HINT" % key), 3, "three hints per step")


# --- In the round ---

func _start(staff_seed: int = 11) -> OfficeRound:
	var level := LEVEL.instantiate()
	(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(level.get_node("Assignment") as Assignment).random_seed = 11
	stage.add_child(level)
	var game: OfficeRound = level.get_node("Round")
	await until(func() -> bool: return game.plan != null, 10.0)
	await steps(30)
	return game


func test_chair_only_after_three_steps() -> void:
	var game := await _start()
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var desk: Workstation = get_tree().get_first_node_in_group("workstations")
	var sabotage: ChairSabotage = desk.get_node("ChairAccident/Sabotage")
	check_equal(game.plan.done_count(), 0, "nothing done yet")
	check_equal(sabotage.blocked_reason(player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"wrench")}), "sleutel")
	Items.of(player).add(&"wrench")
	check_equal(sabotage.blocked_reason(player), Texts.one("HUD_ITEM_NEEDED", {"item": Items.name_of(&"gas_spring")}), "gasveer")
	Items.of(player).add(&"gas_spring")
	check_equal(sabotage.blocked_reason(player), Texts.one("BLOCKED_COLLEAGUES"), "collega's")
	await steps(20)
	check_equal(game.plan.done_count(), 2, "two steps")

	# The prompt says so too.
	player.global_position = sabotage.global_position + Vector3(0.9, 0, 0.3)
	desk.get_node("ComputerAccident/Sabotage").remove_from_group("sabotages")
	await until(func() -> bool: return player.pencil.prompt.contains(Texts.one("BLOCKED_COLLEAGUES")), 2.0)
	check_equal(player.pencil.prompt, "%s: %s" % [Texts.one("ACTION_CHAIR"), Texts.one("BLOCKED_COLLEAGUES")], "prompt")

	(get_tree().get_first_node_in_group("fire_alarm") as FireAlarm).ring()
	check(await until(func() -> bool: return sabotage.can_be_done_by(player), 20.0), "possible after the alarm")
	await steps(20)
	check(game.plan.is_complete(), "all steps")
	check(sabotage.perform(player), "verwisseld")
	check(not Items.of(player).has(&"gas_spring") and Items.of(player).has(&"wrench"), "spring used, wrench stays")
	check_equal(game.plan.done_count(), 3, "stays on the clipboard")


func test_unconscious_and_hidden_do_not_count() -> void:
	await _start()
	var desk: Workstation = get_tree().get_first_node_in_group("workstations")
	check(not ChairSabotage.is_deserted(desk), "vol")
	for person: Person in get_tree().get_nodes_in_group("staff"):
		person.knock_out(60.0)
	check(ChairSabotage.is_deserted(desk), "everyone is asleep")


func test_toeslag_volgens_plan_ongeval_of_aanval() -> void:
	for cause: StringName in [&"office_chair", &"computer", &"pencil"]:
		for child in stage.get_children():
			child.free()
		var game := await _start()
		if cause == &"office_chair":
			for step in game.plan.steps:
				step.is_done = true
		game.assignment.dossier.target.person.health.take_damage(INF, cause)
		var bonus: int = {&"office_chair": OfficeRound.PLAN_BONUS, &"computer": OfficeRound.ACCIDENT_BONUS, &"pencil": 0}[cause]
		check_equal(game.earnings(), OfficeRound.TARGET_FEE + bonus, "amount for %s" % cause)
