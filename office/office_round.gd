class_name OfficeRound
extends Node
## Eén speelronde: hangt getuigen en ongevallen aan wat er in het level staat,
## meldt wat er gebeurt en sluit af zodra het doelwit is uitgeschakeld.

const CHAIR := preload("res://office/accidents/chair/chair_accident.tscn")
const COMPUTER := preload("res://office/accidents/computer/computer_accident.tscn")
## Zo lang blijft het beeld na de klap bij het ongeval.
const REPORT_DELAY := 5.0
const END_DELAY := 9.0
const TARGET_POINTS := 1000
const BYSTANDER_COST := 250
const ALARM_COST := 150

const METHODS: Dictionary[StringName, String] = {
	&"office_chair": "bureaustoel",
	&"computer": "computer",
	&"electrocution": "natte vloer onder stroom",
}

@export var assignment: Assignment

var alarms: int = 0
var is_over: bool = false

var _elapsed: float = 0.0
var _method: String = "onbekend"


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
	return maxi(0, TARGET_POINTS - assignment.bystanders.size() * BYSTANDER_COST - alarms * ALARM_COST)


## De ongevallenmelding van de AI.
static func report(cause: StringName, person_name: String) -> String:
	var texts: Array[String] = ["{naam} is met onmiddellijke ingang niet meer inzetbaar."]
	match cause:
		&"office_chair":
			texts = ChairAccident.REPORTS
		&"computer", &"electrocution":
			texts = ComputerAccident.REPORTS
	var text: String = texts.pick_random()
	return text.format({"naam": person_name})


func _on_staff_ready(profiles: Array[StaffProfile]) -> void:
	for profile in profiles:
		Watcher.attach_to(profile.person)
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		desk.add_child(CHAIR.instantiate())
		desk.add_child(COMPUTER.instantiate())
	_announce("Welkom, consultant. Uw dossier ligt op uw klembord. Druk op Tab.")


func _on_person_died(person: Person, cause: StringName) -> void:
	var text := report(cause, person.display_name)
	await get_tree().create_timer(REPORT_DELAY).timeout
	_announce(text)


func _on_alarm_raised(_person: Person) -> void:
	alarms += 1
	_announce("De beveiliging is onderweg. Blijf staan voor een optimale ervaring.")


func _on_player_caught(_guard: Person) -> void:
	is_over = true


func _on_player_died() -> void:
	if is_over:
		return
	is_over = true
	var lines: Array[String] = [
		"U heeft uzelf beoordeeld en te licht bevonden.",
		"De factuur wordt niet voldaan.",
	]
	get_tree().call_group("office_hud", "show_end", "Assessment onderbroken", "NIET AFGEROND", lines)


func _on_target_eliminated(cause: StringName) -> void:
	_method = METHODS.get(cause, _method)
	await get_tree().create_timer(END_DELAY).timeout
	if is_over:
		return
	is_over = true
	var seconds := int(_elapsed)
	var lines: Array[String] = [
		"Medewerker: %s" % assignment.dossier.target.display_name,
		"Oorzaak: %s" % _method,
		"Onbedoeld beschikbaar gekomen: %d" % assignment.bystanders.size(),
		"Meldingen bij de bewaking: %d" % alarms,
		"Doorlooptijd: %d:%02d" % [seconds / 60, seconds % 60],
		"Beoordeling: %d van %d punten" % [score(), TARGET_POINTS],
	]
	get_tree().call_group("office_hud", "show_end", "Assessment voltooid", "AFGEHANDELD", lines)


func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", text)
