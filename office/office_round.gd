class_name OfficeRound
extends Node
## Eén speelronde: hangt getuigen en ongevallen aan wat er in het level staat,
## meldt wat er gebeurt en rekent af als de speler met de lift vertrekt.
##
## Een doelwit levert altijd geld op. Extra slachtoffers ook, maar alleen als er
## bij vertrek geen getuige meer leeft.

const CHAIR := preload("res://office/accidents/chair/chair_accident.tscn")
const COMPUTER := preload("res://office/accidents/computer/computer_accident.tscn")
## Ongevallen die maar op één plek kunnen: meubel in het level en de scène.
const ON_FURNITURE: Dictionary[NodePath, PackedScene] = {
	^"Floor/Rooms/Kantoortuin/OpenOffice/Shell/LooseWindow": preload("res://office/accidents/window/window_accident.tscn"),
	^"Floor/Rooms/Kopieerruimte/Furniture/Copier": preload("res://office/accidents/copier/copier_accident.tscn"),
	^"Floor/Rooms/Kantine/Furniture/CoffeeMachine": preload("res://office/accidents/coffee/coffee_accident.tscn"),
	^"Floor/Rooms/Kantine/Furniture/Cake": preload("res://office/accidents/cake/cake_accident.tscn"),
	^"Floor/Rooms/Toiletten/Furniture/Bucket": preload("res://office/accidents/suds/suds_bucket.tscn"),
}
## Zo lang blijft het beeld na de klap bij het ongeval.
const REPORT_DELAY := 5.0
## Doden door hetzelfde binnen deze tijd horen bij één melding.
const GROUP_TIME := 6.0
const TARGET_FEE := 1000
## Toeslag als een doelwit door een ongeval omkwam, of door dat uit het plan.
const ACCIDENT_BONUS := 250
const PLAN_BONUS := 500
const EXTRA_FEE := 250
## Tekst voor het eindformulier als iemand de speler heeft omgebracht.
const BEATEN_BY: Dictionary[StringName, String] = {
	&"baton": "END_BEATEN",
	&"fist": "END_COLLEAGUE",
	&"thrown": "END_COLLEAGUE",
}

@export var assignment: Assignment
## Uit voor tests die zelf één ongeval ophangen.
@export var with_furniture_accidents: bool = true

var alarms: int = 0
var is_over: bool = false
## Alle doelwitten zijn weg; hij moet alleen nog wegkomen.
var is_won: bool = false
## De plannen van deze ronde, vanaf dat het personeel er is.
var plans: Array[AccidentPlan] = []
## Het eerste: de bureaustoel. Null tot het personeel er is.
var plan: AccidentPlan:
	get:
		return null if plans.is_empty() else plans[0]

var _elapsed: float = 0.0
var _last_reported: Dictionary[StringName, float] = {}
## Toeslag per doelwit dat al weg is.
var _bonuses: Array[int] = []
var _has_warned: bool = false
var _dead_backup: int = 0


func _enter_tree() -> void:
	Events.staff_ready.connect(_on_staff_ready)
	Events.person_died.connect(_on_person_died)
	Events.alarm_raised.connect(_on_alarm_raised)
	Events.player_caught.connect(_on_player_caught)
	Events.player_recognised.connect(_on_player_recognised)


func _ready() -> void:
	add_to_group("office_round")
	assignment.target_eliminated.connect(_on_target_eliminated)
	assignment.completed.connect(_on_targets_done)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.health.died.connect(_on_player_died)


func _process(delta: float) -> void:
	if not is_over:
		_elapsed += delta


## Wat hij krijgt als hij nu vertrekt.
func earnings() -> int:
	return _bonuses.size() * TARGET_FEE + _bonuses.reduce(func(sum: int, bonus: int) -> int: return sum + bonus, 0) \
			+ (vacancies() * EXTRA_FEE if witnesses().is_empty() else 0)


## Extra slachtoffers. Ingehuurde bewakers tellen niet als personeel.
func vacancies() -> int:
	return assignment.bystanders.size() - _dead_backup


## Iedereen die de speler iets zag doen en nog leeft.
func witnesses() -> Array[Person]:
	var result: Array[Person] = []
	for watcher: Watcher in get_tree().get_nodes_in_group("watchers"):
		if watcher.saw_player and not watcher.person.health.is_dead:
			result.append(watcher.person)
	return result


## De ongevallenmelding van de AI. Een nieuw ongeval met oorzaak "slide" heeft
## alleen REPORT_SLIDE_1 en verder, en METHOD_SLIDE nodig.
static func report(cause: StringName, person_name: String) -> String:
	var key := "REPORT_" + String(cause).to_upper()
	return Texts.pick(key if Texts.count(key) > 0 else "REPORT_OTHER", {"name": person_name})


## Hoe een oorzaak op het eindformulier heet.
static func method(cause: StringName) -> String:
	var key := "METHOD_" + String(cause).to_upper()
	return Texts.one(key if Texts.has(key) else "METHOD_UNKNOWN")


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	var nerves := Nerves.new()
	nerves.name = "Nerves"
	add_child(nerves)
	for profile in profiles:
		_equip(profile.person)
		if profile.job == StaffProfile.Job.CLEANER:
			BloodDuty.attach_to(profile.person)
	var backup := Reinforcements.new()
	backup.name = "Reinforcements"
	backup.arrived.connect(_on_backup_arrived)
	add_child(backup)
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		desk.add_child(CHAIR.instantiate())
		desk.add_child(COMPUTER.instantiate())
	if with_furniture_accidents:
		for path in ON_FURNITURE:
			get_parent().get_node(path).add_child(ON_FURNITURE[path].instantiate())
		add_child(TreatBreak.new())
	# Onder de verdieping, zodat de melders met hun muur mee vervagen.
	get_parent().get_node("Floor").add_child(FireAlarm.new())
	add_child(Crowd.new())
	if with_furniture_accidents:
		add_child(LooseWeapons.new())
	PatchPanel.place(get_parent())
	_start_plan()
	var exit := LiftExit.new()
	exit.name = "LiftExit"
	exit.assignment = assignment
	exit.performed.connect(_leave)
	get_parent().add_child(exit)
	_announce("ROUND_WELCOME_ALL" if assignment.is_everyone() else "ROUND_WELCOME" if assignment.targets.size() == 1 \
			else "ROUND_WELCOME_MORE")


## Wat iedereen nodig heeft om de speler te betrappen, aan te vallen en te
## worden aangepakt.
func _equip(person: Person) -> void:
	Watcher.attach_to(person)
	PersonActions.attach_to(person)
	Fighter.attach_to(person)


func _on_backup_arrived(guard: Person) -> void:
	_equip(guard)
	_announce("ROUND_BACKUP")


func _start_plan() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var level := get_parent()
	plans = [ChairPlan.create(player, get_tree().get_first_node_in_group("workstations")),
			ComputerPlan.create(player, level), WindowPlan.create(player, level),
			CopierPlan.create(player, level), SudsPlan.create(player, level),
			CakePlan.create(player, level), CoffeePlan.create(player, level)]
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
	# Valt er een hele groep, dan volstaat één melding.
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


## De lift in. Vanaf hier kan niemand hem nog iets maken.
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


## De factuur, regel voor regel.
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


## Een code, of een tekst die al vertaald is.
func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", Texts.one(text))
