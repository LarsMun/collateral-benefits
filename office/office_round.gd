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

const METHODS: Dictionary[StringName, String] = {
	&"office_chair": "bureaustoel",
	&"computer": "computer",
	&"window": "raam",
	&"pencil": "potlood",
	&"cake": "traktatie",
	&"coffee": "koffieautomaat",
	&"copier": "kopieerapparaat",
	&"electrocution": "natte vloer onder stroom",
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
	return maxi(0, points - assignment.bystanders.size() * BYSTANDER_COST - alarms * ALARM_COST)


## Viel het doelwit door de gewenste oorzaak? Tot die tijd kan dat nog.
func is_as_planned() -> bool:
	return plan == null or _cause == &"" or _cause == plan.cause


## De ongevallenmelding van de AI.
static func report(cause: StringName, person_name: String) -> String:
	var texts: Array[String] = ["{naam} is met onmiddellijke ingang niet meer inzetbaar."]
	match cause:
		&"office_chair":
			texts = ChairAccident.REPORTS
		&"computer", &"electrocution":
			texts = ComputerAccident.REPORTS
		&"coffee":
			texts = CoffeeAccident.REPORTS
		&"cake":
			texts = CakeAccident.REPORTS
		&"pencil":
			texts = PencilReview.REPORTS
		&"window":
			texts = WindowAccident.REPORTS
		&"copier":
			texts = CopierAccident.REPORTS
	var text: String = texts.pick_random()
	return text.format({"naam": person_name})


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	for profile in profiles:
		Watcher.attach_to(profile.person)
		PersonActions.attach_to(profile.person)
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
	_start_plan()
	_announce("Welkom, consultant. Uw dossier ligt op uw klembord. Druk op Tab.")


func _start_plan() -> void:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	plan = ChairPlan.create(player, get_tree().get_first_node_in_group("workstations"))
	plan.step_completed.connect(_on_step_completed)
	plan.completed.connect(func() -> void:
		_announce("Het plan is volledig. De uitvoering is aan u."))
	add_child(plan)


func _on_step_completed(step: PlanStep) -> void:
	Sfx.play_ui(self, &"stamp", -12.0)
	_announce(step.comment)


func _on_person_died(person: Person, cause: StringName) -> void:
	# Valt er een hele groep, dan volstaat één melding.
	if _last_reported.get(cause, -INF) > _elapsed - GROUP_TIME:
		return
	_last_reported[cause] = _elapsed
	var text := report(cause, person.display_name)
	await get_tree().create_timer(REPORT_DELAY).timeout
	_announce(text)


func _on_alarm_raised(_person: Person) -> void:
	if is_won:
		return
	alarms += 1
	_announce("De beveiliging is onderweg. Blijf staan voor een optimale ervaring.")


func _on_player_caught(_guard: Person) -> void:
	is_over = true


func _on_player_died() -> void:
	if is_over or is_won:
		return
	is_over = true
	var lines: Array[String] = [
		"U heeft uzelf beoordeeld en te licht bevonden.",
		"De factuur wordt niet voldaan.",
	]
	get_tree().call_group("office_hud", "show_end", "Assessment onderbroken", "NIET AFGEROND", lines)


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
		"Medewerker: %s" % assignment.dossier.target.display_name,
		"Oorzaak: %s" % METHODS.get(_cause, "onbekend"),
		"Stappen voltooid: %d van %d" % [plan.done_count(), plan.steps.size()],
		"Onbedoeld beschikbaar gekomen: %d" % assignment.bystanders.size(),
		"Meldingen bij de bewaking: %d" % alarms,
		"Doorlooptijd: %d:%02d" % [seconds / 60, seconds % 60],
		"Beoordeling: %d van %d punten" % [score(), TARGET_POINTS],
	]
	if not is_as_planned():
		lines.insert(2, "Oorzaak wijkt af van het plan.")
	get_tree().call_group("office_hud", "show_end", "Assessment voltooid", "AFGEHANDELD", lines)


func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", text)
