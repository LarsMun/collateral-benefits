class_name Witness
extends Watcher
## Een medewerker die de speler kan betrappen. Hij schrikt, rent naar de
## bewaking en slaat alarm, tenzij de speler hem onderweg geruststelt.

enum State { WATCHING, STARTLED, RUNNING, REPORTING, UNHEARD, CALMED }

const CALM_REACH := 1.6
const RUN_SPEED := 2.5
const STARTLE_TIME := 0.9
const REPORT_TIME := 2.0
const UNHEARD_TIME := 3.0
const CALM_TIME := 2.4
## Komt hij er dan nog niet, dan is de weg versperd en laat hij het zitten.
const MAX_RUN_TIME := 60.0

const EXCUSES: Array[String] = [
	"Dit is een procedure.",
	"Dit staat gewoon in de planning.",
	"U hebt hier de mail over gehad.",
	"Het is een pilot.",
	"Ik ben van extern.",
	"Dit is al afgestemd.",
	"Dit valt onder onderhoud.",
	"Uw feedback is genoteerd.",
]
const SHOUTS: Array[String] = ["Hé! Wat doet u daar?", "Dat staat niet in het protocol!",
		"Dit ga ik melden!"]
const SHOUT_AGAIN := "Niet nog een procedure!"
const MURDER_SHOUTS: Array[String] = ["Dit was geen ongeval!", "Er zit een potlood in!",
		"Die beoordeling klopt niet!"]
const MURDER_REPORT := "Een collega is afgerond. Met potlood."
const REPORTS: Array[String] = ["Iemand doet iets. Met een potlood.",
		"Ik wil een melding doen."]
const UNHEARD: Array[String] = ["Niemand. Er ligt wel een formulier.",
		"De bewaking is tijdelijk niet ingevuld."]

var state := State.WATCHING
## Hij is één keer gerustgesteld. Dat werkt geen tweede keer.
var was_fooled: bool = false

var _timer: float = 0.0
## Het lichaam waar hij melding van gaat doen, of null.
var _murdered: Person


func _ready() -> void:
	super()
	add_to_group("witnesses")
	person.arrived.connect(_on_arrived)


## Kan de speler hem nu aanhouden?
func can_be_calmed_by(actor: Node3D) -> bool:
	return (state == State.STARTLED or state == State.RUNNING) and not was_fooled \
			and not person.health.is_dead and not person.is_slipping() \
			and _distance_to(actor) <= CALM_REACH and _is_clear(actor)


## Stelt hem gerust met een smoes. Geeft false als het niet lukt.
func calm(actor: Node3D) -> bool:
	if not can_be_calmed_by(actor):
		return false
	was_fooled = true
	_murdered = null
	_enter(State.CALMED)
	person.act(CharacterLook.Action.IDLE)
	_face(actor.global_position)
	Speech.say(actor, EXCUSES.pick_random(), CALM_TIME)
	Events.person_calmed.emit(person)
	return true


func _is_busy() -> bool:
	return state != State.WATCHING


func _is_alert() -> bool:
	return state in [State.STARTLED, State.RUNNING, State.REPORTING]


func _on_noticed(player: Node3D) -> bool:
	if not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_murdered = null
	_enter(State.STARTLED)
	_startle(player.global_position)
	Sfx.play(self, &"exclaim", global_position, -4.0)
	Speech.say(person, SHOUT_AGAIN if was_fooled else SHOUTS.pick_random(), 1.8)
	Events.person_alarmed.emit(person)
	return true


## Meteen naar de bewaking. Hij weet waar het lichaam ligt, niet wie het deed.
func _on_murder_found(body: Person) -> bool:
	if not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_murdered = body
	_enter(State.STARTLED)
	_startle(body.global_position)
	Sfx.play(self, &"scream", global_position, -10.0)
	Speech.say(person, MURDER_SHOUTS.pick_random(), 1.8)
	Events.person_alarmed.emit(person)
	return true


func _act(delta: float) -> void:
	_timer += delta
	match state:
		State.STARTLED:
			if _timer >= STARTLE_TIME:
				_run_for_help()
		State.RUNNING:
			if _timer >= MAX_RUN_TIME:
				_finish()
		State.REPORTING:
			if _timer >= REPORT_TIME:
				_finish()
		State.UNHEARD:
			if _timer >= UNHEARD_TIME:
				_finish()
				Events.alarm_cleared.emit()
		State.CALMED:
			if _timer >= CALM_TIME:
				_finish()


func _enter(new_state: State) -> void:
	state = new_state
	_timer = 0.0


func _run_for_help() -> void:
	var nearest: Spot = null
	for spot in Spot.of_kind(get_tree(), Spot.Kind.GUARD):
		if nearest == null or _distance_to(spot) < _distance_to(nearest):
			nearest = spot
	_enter(State.RUNNING)
	if nearest:
		_run_to(nearest.global_position, RUN_SPEED)
	else:
		_report() # geen bewakingsruimte: dan maar ter plekke


func _on_arrived() -> void:
	if state == State.RUNNING and person.controller == self:
		_report()


func _report() -> void:
	_enter(State.REPORTING)
	person.act(CharacterLook.Action.TALK)
	var line: String = REPORTS.pick_random()
	if is_instance_valid(_murdered):
		_murdered.set_meta(&"reported", true)
		line = MURDER_REPORT
	Events.alarm_raised.emit(person)
	if GuardDuty.any_active(get_tree()):
		Speech.say(person, line, REPORT_TIME)
		Sfx.play(self, &"alarm", global_position, -12.0)
	else:
		_enter(State.UNHEARD)
		Speech.say(person, UNHEARD.pick_random(), UNHEARD_TIME)


func _finish() -> void:
	_enter(State.WATCHING)
	_let_go()


func _abort() -> void:
	var was := state
	_enter(State.WATCHING)
	if was == State.UNHEARD:
		Events.alarm_cleared.emit()
