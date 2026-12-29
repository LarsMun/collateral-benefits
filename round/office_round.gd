class_name OfficeRound
extends Node
## One round of play: attaches witnesses and accidents to what is in the level,
## reports what happens and settles up when the player leaves by the lift.
##
## A target always earns money. Extra victims do too, but only if no
## witness is still alive at departure.

## Accidents on every workstation, by the cause of their plan.
const ON_DESKS: Dictionary[StringName, PackedScene] = {
	&"office_chair": preload("res://accidents/chair/chair_accident.tscn"),
	&"computer": preload("res://accidents/computer/computer_accident.tscn"),
}
## Accidents on a kind of furniture: the furniture's group, the cause of the
## plan and the scene. Every piece of furniture in that group gets one; none in
## the level, no accident.
const ON_FURNITURE: Dictionary[StringName, Array] = {
	&"loose_windows": [&"window", preload("res://accidents/window/window_accident.tscn")],
	&"copiers": [&"copier", preload("res://accidents/copier/copier_accident.tscn")],
	&"coffee_machines": [&"coffee", preload("res://accidents/coffee/coffee_accident.tscn")],
	&"cakes": [&"cake", preload("res://accidents/cake/cake_accident.tscn")],
	&"cleaning_buckets": [&"suds", preload("res://accidents/suds/suds_bucket.tscn")],
}
## How long the view stays with the accident after the blow.
const REPORT_DELAY := 5.0
## Deaths by the same cause within this time belong to one report.
const GROUP_TIME := 6.0
const TARGET_FEE := 1000
## Bonus when a target died in an accident, or in the one from the plan.
const ACCIDENT_BONUS := 250
const PLAN_BONUS := 500
const EXTRA_FEE := 250
## Text for the end form when someone killed the player.
const BEATEN_BY: Dictionary[StringName, String] = {
	&"baton": "END_BEATEN",
	&"fist": "END_COLLEAGUE",
	&"thrown": "END_COLLEAGUE",
}

@export var assignment: Assignment
## Off for tests that set up one accident themselves.
@export var with_furniture_accidents: bool = true

var alarms: int = 0
var is_over: bool = false
## All targets are gone; he only has to get away.
var is_won: bool = false
## The plans of this round, from the moment the staff is there.
var plans: Array[AccidentPlan] = []
## The first one: the office chair. Null until the staff is there.
var plan: AccidentPlan:
	get:
		return null if plans.is_empty() else plans[0]

var _elapsed: float = 0.0
var _last_reported: Dictionary[StringName, float] = {}
## Bonus per target that is already gone.
var _bonuses: Array[int] = []
var _has_warned: bool = false
var _dead_backup: int = 0


func _enter_tree() -> void:
	PeopleEvents.staff_ready.connect(_on_staff_ready)
	PeopleEvents.person_died.connect(_on_person_died)
	PeopleEvents.alarm_raised.connect(_on_alarm_raised)
	PeopleEvents.player_caught.connect(_on_player_caught)
	PeopleEvents.player_recognised.connect(_on_player_recognised)


func _ready() -> void:
	add_to_group("office_round")
	assignment.target_eliminated.connect(_on_target_eliminated)
	assignment.completed.connect(_on_targets_done)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.health.died.connect(_on_player_died)


func _process(delta: float) -> void:
	if not is_over:
		_elapsed += delta


## What he gets if he leaves now.
func earnings() -> int:
	return _bonuses.size() * TARGET_FEE + _bonuses.reduce(func(sum: int, bonus: int) -> int: return sum + bonus, 0) \
			+ (vacancies() * EXTRA_FEE if witnesses().is_empty() else 0)


## Extra victims. Hired guards do not count as staff.
func vacancies() -> int:
	return assignment.bystanders.size() - _dead_backup


## Everyone who saw the player do something and is still alive.
func witnesses() -> Array[Person]:
	var result: Array[Person] = []
	for watcher: Watcher in get_tree().get_nodes_in_group("watchers"):
		if watcher.saw_player and not watcher.person.health.is_dead:
			result.append(watcher.person)
	return result


## The AI's accident report. A new accident with cause "slide" only needs
## REPORT_SLIDE_1 onwards, and METHOD_SLIDE.
static func report(cause: StringName, person_name: String) -> String:
	var key := "REPORT_" + String(cause).to_upper()
	return Texts.pick(key if Texts.count(key) > 0 else "REPORT_OTHER", {"name": person_name})


## What a cause is called on the end form.
static func method(cause: StringName) -> String:
	var key := "METHOD_" + String(cause).to_upper()
	return Texts.one(key if Texts.has(key) else "METHOD_UNKNOWN")


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	var nerves := Nerves.new()
	nerves.name = "Nerves"
	add_child(nerves)
	for profile in profiles:
		_equip(profile.person)
		if profile.role.mops_blood:
			BloodDuty.attach_to(profile.person)
	var backup := Reinforcements.new()
	backup.name = "Reinforcements"
	backup.arrived.connect(_on_backup_arrived)
	add_child(backup)
	# What was hung per cause, to take it away again if its plan cannot be made.
	var hung: Dictionary[StringName, Array] = {}
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		for cause in ON_DESKS:
			hung.get_or_add(cause, []).append(_hang(ON_DESKS[cause], desk))
	if with_furniture_accidents:
		for group in ON_FURNITURE:
			for furniture in get_tree().get_nodes_in_group(group):
				hung.get_or_add(ON_FURNITURE[group][0], []).append(_hang(ON_FURNITURE[group][1], furniture))
		add_child(TreatBreak.new())
	# Below the floor, so the reporters fade along with their wall.
	var floor := get_tree().get_first_node_in_group("floor")
	(floor if floor != null else get_parent()).add_child(FireAlarm.new())
	add_child(Crowd.new())
	if with_furniture_accidents:
		add_child(LooseWeapons.new())
	# Only with a server room: that is where the owner goes to look.
	if not Spot.of_kind(get_tree(), Spot.Kind.SERVER).is_empty():
		PatchPanel.place(get_parent())
	_start_plan()
	_take_down(hung)
	var exit := LiftExit.new()
	exit.name = "LiftExit"
	exit.assignment = assignment
	exit.performed.connect(_leave)
	get_parent().add_child(exit)
	_announce("ROUND_WELCOME_ALL" if assignment.is_everyone() else "ROUND_WELCOME" if assignment.targets.size() == 1 \
			else "ROUND_WELCOME_MORE")


## What everyone needs to catch the player, attack him and to
## be dealt with.
func _equip(person: Person) -> void:
	Watcher.attach_to(person)
	PersonActions.attach_to(person)
	Fighter.attach_to(person)


func _hang(scene: PackedScene, furniture: Node) -> Node:
	var accident := scene.instantiate()
	furniture.add_child(accident)
	return accident


## An accident without a plan does not take part: no prompt, nothing armed.
func _take_down(hung: Dictionary[StringName, Array]) -> void:
	for cause in hung:
		if not plans.any(func(each: AccidentPlan) -> bool: return each.cause == cause):
			for accident: Node in hung[cause]:
				accident.free()


func _on_backup_arrived(guard: Person) -> void:
	_equip(guard)
	_announce("ROUND_BACKUP")


func _start_plan() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var level := get_parent()
	var made: Array[AccidentPlan] = [ChairPlan.create(player, get_tree().get_first_node_in_group("workstations")),
			ComputerPlan.create(player, level), WindowPlan.create(player, level),
			CopierPlan.create(player, level), SudsPlan.create(player, level),
			CakePlan.create(player, level), CoffeePlan.create(player, level)]
	# A plan is null when its accident cannot happen in this level.
	plans.assign(made.filter(func(each: AccidentPlan) -> bool: return each != null))
	for each in plans:
		each.step_completed.connect(_on_step_completed)
		each.completed.connect(_announce.bind("ROUND_PLAN_DONE"))
		add_child(each)


func _on_step_completed(step: PlanStep) -> void:
	Sfx.play_ui(self, &"stamp", -12.0)
	_announce(step.comment)


func _on_person_died(person: Person, cause: StringName) -> void:
	if person.is_in_group("backup"):
		_dead_backup += 1
	# If a whole group falls, one report is enough.
	if _last_reported.get(cause, -INF) > _elapsed - GROUP_TIME:
		return
	_last_reported[cause] = _elapsed
	var text := report(cause, person.display_name)
	await get_tree().create_timer(REPORT_DELAY).timeout
	_announce(text)


func _on_alarm_raised(person: Person) -> void:
	if is_over:
		return
	alarms += 1
	var source := Watcher.of(person) if person != null else null
	_announce("ROUND_ALARM" if source == null or source.knows_culprit else "ROUND_ALARM_UNKNOWN")


func _on_player_caught(_guard: Person) -> void:
	is_over = true


func _on_player_died() -> void:
	if is_over:
		return
	is_over = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var lines := Texts.all("END_SELF")
	if player.health.last_cause in BEATEN_BY:
		lines = [Texts.pick(BEATEN_BY[player.health.last_cause]), Texts.one("END_SELF_2")]
	get_tree().call_group("office_hud", "show_end", "END_INTERRUPTED", "END_STAMP_OPEN", lines)


func _on_player_recognised(person: Person) -> void:
	if not _has_warned and not is_over:
		_has_warned = true
		_announce(Texts.one("ROUND_WITNESS", {"name": person.display_name}))


func _on_target_eliminated(person: Person, cause: StringName) -> void:
	_bonuses.append(PLAN_BONUS if plans.any(func(each: AccidentPlan) -> bool: return each.cause == cause and each.is_complete()) else 0 if person.was_attacked() else ACCIDENT_BONUS)


func _on_targets_done() -> void:
	is_won = true
	_announce("ROUND_LIFT")


## Into the lift. From here on nobody can do anything to him.
func _leave() -> void:
	if is_over:
		return
	is_over = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.is_untouchable = true
	player.finish()
	player.fight.drop_weapon()
	player.set_physics_process(false)
	var lines := _bill()
	Career.complete(earnings())
	lines.append(Texts.one("END_BALANCE", {"amount": Career.euros(Career.money)}))
	LiftExit.open_doors(get_parent(), 0.9)
	player.look.play(CharacterLook.Action.WALK)
	player.rotation.y = 0.0
	var walk := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	walk.tween_property(player, "global_position", Vector3(0, player.global_position.y, 0.72), 1.0).set_delay(0.3)
	walk.tween_callback(player.look.hide)
	walk.tween_interval(0.7)
	await walk.finished
	get_tree().call_group("office_hud", "show_end", "END_COMPLETE", "END_STAMP_CLOSED", lines,
			"END_NEXT" if Career.level > 1 else "END_AGAIN")


## The invoice, line by line.
func _bill() -> Array[String]:
	var bonus: int = _bonuses.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
	var lines: Array[String] = [Texts.one("END_TARGETS", {"count": _bonuses.size(), "amount": Career.euros(_bonuses.size() * TARGET_FEE)})]
	if bonus > 0:
		lines.append(Texts.one("END_ACCIDENTS", {"count": _bonuses.filter(func(each: int) -> bool: return each > 0).size(),
				"amount": Career.euros(bonus)}))
	if vacancies() > 0:
		var seen := witnesses().size()
		lines.append(Texts.one("END_EXTRA", {"count": vacancies(), "amount": Career.euros(vacancies() * EXTRA_FEE)}) if seen == 0 \
				else Texts.one("END_EXTRA_LOST", {"count": vacancies(), "witnesses": seen}))
	var seconds := int(_elapsed)
	lines.append_array([
		Texts.one("END_ALARMS", {"count": alarms}),
		Texts.one("END_TIME", {"time": "%d:%02d" % [seconds / 60, seconds % 60]}),
		Texts.one("END_PAID", {"amount": Career.euros(earnings())}),
	])
	return lines


## A code, or a text that is already translated.
func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", Texts.one(text))
