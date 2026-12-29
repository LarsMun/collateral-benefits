class_name RoundState
extends Node
## How the round stands: how long it has run, how many alarms, whether all
## targets are gone and whether it is over. Announces what happens.

## How long the view stays with the accident after the blow.
const REPORT_DELAY := 5.0
## Deaths by the same cause within this time belong to one report.
const GROUP_TIME := 6.0

var assignment: Assignment
var alarms: int = 0
var is_over: bool = false
## All targets are gone; he only has to get away.
var is_won: bool = false
## Seconds played, until it is over.
var elapsed: float = 0.0

var _last_reported: Dictionary[StringName, float] = {}
var _has_warned: bool = false


func _enter_tree() -> void:
	PeopleEvents.person_died.connect(_on_person_died)
	PeopleEvents.alarm_raised.connect(_on_alarm_raised)
	PeopleEvents.player_caught.connect(_on_player_caught)
	PeopleEvents.player_recognised.connect(_on_player_recognised)


func _ready() -> void:
	assignment.completed.connect(_on_targets_done)


func _process(delta: float) -> void:
	if not is_over:
		elapsed += delta


## A code, or a text that is already translated, on the HUD.
static func announce(from: Node, text: String) -> void:
	from.get_tree().call_group("office_hud", "announce", Texts.one(text))


## The AI's accident report. A new accident with cause "slide" only needs
## REPORT_SLIDE_1 onwards, and METHOD_SLIDE.
static func report(cause: StringName, person_name: String) -> String:
	var key := "REPORT_" + String(cause).to_upper()
	return Texts.pick(key if Texts.count(key) > 0 else "REPORT_OTHER", {"name": person_name})


func _on_person_died(person: Person, cause: StringName) -> void:
	# If a whole group falls, one report is enough.
	if _last_reported.get(cause, -INF) > elapsed - GROUP_TIME:
		return
	_last_reported[cause] = elapsed
	var text := report(cause, person.display_name)
	await get_tree().create_timer(REPORT_DELAY).timeout
	announce(self, text)


func _on_alarm_raised(person: Person) -> void:
	if is_over:
		return
	alarms += 1
	var source := Watcher.of(person) if person != null else null
	announce(self, "ROUND_ALARM" if source == null or source.knows_culprit else "ROUND_ALARM_UNKNOWN")


func _on_player_caught(_guard: Person) -> void:
	is_over = true


func _on_player_recognised(person: Person) -> void:
	if not _has_warned and not is_over:
		_has_warned = true
		announce(self, Texts.one("ROUND_WITNESS", {"name": person.display_name}))


func _on_targets_done() -> void:
	is_won = true
	announce(self, "ROUND_LIFT")
