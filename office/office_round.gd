class_name OfficeRound
extends Node
## Eén speelronde: hangt getuigen en ongevallen aan wat er in het level staat,
## meldt wat er gebeurt en sluit af zodra het doelwit is uitgeschakeld.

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
const END_DELAY := 9.0
## Doden door hetzelfde binnen deze tijd horen bij één melding.
const GROUP_TIME := 6.0
const TARGET_POINTS := 1000
## Het doelwit is weg, maar niet zoals afgesproken.
const OFF_PLAN_POINTS := 500
const BYSTANDER_COST := 250
const ALARM_COST := 150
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
## Het doelwit is uitgeschakeld. Wat er nu nog gebeurt, maakt er geen nederlaag van.
var is_won: bool = false
## De stappen van deze ronde, vanaf dat het personeel er is.
var plan: AccidentPlan

var _elapsed: float = 0.0
var _last_reported: Dictionary[StringName, float] = {}
var _cause: StringName = &""
var _dead_backup: int = 0


func _enter_tree() -> void:
	Events.staff_ready.connect(_on_staff_ready)
	Events.person_died.connect(_on_person_died)
	Events.alarm_raised.connect(_on_alarm_raised)
	Events.player_caught.connect(_on_player_caught)


func _ready() -> void:
	assignment.target_eliminated.connect(_on_target_eliminated)
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.health.died.connect(_on_player_died)


func _process(delta: float) -> void:
	if not is_over:
		_elapsed += delta


func score() -> int:
	var points := TARGET_POINTS if is_as_planned() else OFF_PLAN_POINTS
	return maxi(0, points - vacancies() * BYSTANDER_COST - alarms * ALARM_COST)


## Onbedoelde slachtoffers. Ingehuurde bewakers tellen niet als personeel.
func vacancies() -> int:
	return assignment.bystanders.size() - _dead_backup


## Viel het doelwit door de gewenste oorzaak? Tot die tijd kan dat nog.
func is_as_planned() -> bool:
	return plan == null or _cause == &"" or _cause == plan.cause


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
	_start_plan()
	_announce("ROUND_WELCOME")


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
	plan = ChairPlan.create(player, get_tree().get_first_node_in_group("workstations"))
	plan.step_completed.connect(_on_step_completed)
	plan.completed.connect(func() -> void:
		_announce("ROUND_PLAN_DONE"))
	add_child(plan)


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
	if is_won:
		return
	alarms += 1
	var source := Watcher.of(person) if person != null else null
	_announce("ROUND_ALARM" if source == null or source.knows_culprit else "ROUND_ALARM_UNKNOWN")


func _on_player_caught(_guard: Person) -> void:
	is_over = true


func _on_player_died() -> void:
	if is_over or is_won:
		return
	is_over = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	var lines := Texts.all("END_SELF")
	if player.health.last_cause in BEATEN_BY:
		lines = [Texts.pick(BEATEN_BY[player.health.last_cause]), Texts.one("END_SELF_2")]
	get_tree().call_group("office_hud", "show_end", "END_INTERRUPTED", "END_STAMP_OPEN", lines)


func _on_target_eliminated(cause: StringName) -> void:
	_cause = cause
	is_won = true
	var player := get_tree().get_first_node_in_group("player") as Consultant
	player.is_untouchable = true
	await get_tree().create_timer(END_DELAY).timeout
	if is_over:
		return
	is_over = true
	player.finish()
	var seconds := int(_elapsed)
	var lines: Array[String] = [
		Texts.one("END_SUBJECT", {"name": assignment.dossier.target.display_name}),
		Texts.one("END_CAUSE", {"cause": method(_cause)}),
		Texts.one("END_STEPS", {"done": plan.done_count(), "total": plan.steps.size()}),
		Texts.one("END_BYSTANDERS", {"count": vacancies()}),
		Texts.one("END_ALARMS", {"count": alarms}),
		Texts.one("END_TIME", {"time": "%d:%02d" % [seconds / 60, seconds % 60]}),
		Texts.one("END_SCORE", {"points": score(), "total": TARGET_POINTS}),
	]
	if not is_as_planned():
		lines.insert(2, Texts.one("END_OFF_PLAN"))
	get_tree().call_group("office_hud", "show_end", "END_COMPLETE", "END_STAMP_CLOSED", lines)


## Een code, of een tekst die al vertaald is.
func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", Texts.one(text))
