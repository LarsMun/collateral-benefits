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
const BLOOD_REPORT_CHANCE := 0.85


var state := State.WATCHING
## Hij is één keer gerustgesteld. Dat werkt geen tweede keer.
var was_fooled: bool = false

var _timer: float = 0.0
var _help_at: Vector3
## Het lichaam waar hij melding van gaat doen, of null.
var _murdered: Person
## Hij gaat bloed melden, geen mens.
var _has_blood: bool = false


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
	saw_player = false
	_murdered = null
	_enter(State.CALMED)
	person.act(CharacterLook.Action.IDLE)
	_face(actor.global_position)
	Speech.say(actor, Texts.pick("CONSULTANT_EXCUSE"), CALM_TIME)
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
	_has_blood = false
	knows_culprit = true
	_enter(State.STARTLED)
	_startle(player.global_position)
	Sfx.play(self, &"exclaim", global_position, -4.0)
	Speech.say(person, Texts.pick("WITNESS_AGAIN" if was_fooled else "WITNESS_SHOUT"), 1.8)
	Events.person_alarmed.emit(person)
	return true


## Meteen naar de bewaking. Hij weet waar het lichaam ligt, niet wie het deed.
func _on_murder_found(body: Person) -> bool:
	if not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_murdered = body
	knows_culprit = false
	_has_blood = false
	_enter(State.STARTLED)
	_startle(body.global_position)
	Sfx.play(self, &"scream", global_position, -10.0)
	Speech.say(person, Texts.pick("WITNESS_MURDER" if body.health.last_cause == PencilReview.CAUSE else "WITNESS_BEATEN"), 1.8)
	Events.person_alarmed.emit(person)
	return true


## Niet elke vlek is het melden waard, maar meestal wel.
func _on_blood_found() -> void:
	if randf() > BLOOD_REPORT_CHANCE:
		Speech.say(person, Texts.pick("WITNESS_BLOOD_LEAVE"))
		return
	_murdered = null
	_has_blood = true
	knows_culprit = false
	Events.person_alarmed.emit(person)
	_run_for_help()


## Hij zag een aanval en gaat er meteen vandoor. Onwaar als dat nu niet kan.
func run_from(attacker: Node3D) -> bool:
	if attacker == null or person.is_helpless() or not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_murdered = null
	_has_blood = false
	seen_at = attacker.global_position
	knows_culprit = true
	suspicion = 0.0
	Sfx.play(self, &"scream", global_position, -10.0)
	Speech.say(person, Texts.pick("FIGHT_FLEE"), 1.8)
	Events.person_alarmed.emit(person)
	_run_for_help()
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
			elif not person.is_walking and not person.is_changing_seat():
				_run_to(_help_at, RUN_SPEED) # iets hield hem op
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
		_help_at = nearest.global_position
		_run_to(_help_at, RUN_SPEED)
	else:
		_report() # geen bewakingsruimte: dan maar ter plekke


func _on_arrived() -> void:
	if state == State.RUNNING and person.controller == self:
		_report()


func _report() -> void:
	_enter(State.REPORTING)
	person.act(CharacterLook.Action.TALK)
	var line := Texts.pick("WITNESS_REPORT")
	if is_instance_valid(_murdered):
		_murdered.set_meta(&"reported", true)
		line = Texts.one("WITNESS_MURDER_REPORT" if _murdered.health.last_cause == PencilReview.CAUSE \
				else "WITNESS_BEATEN_REPORT")
	elif _has_blood:
		line = Texts.one("WITNESS_BLOOD_REPORT")
	Events.alarm_raised.emit(person)
	if GuardDuty.any_active(get_tree()):
		Speech.say(person, line, REPORT_TIME)
		Sfx.play(self, &"alarm", global_position, -12.0)
	else:
		_enter(State.UNHEARD)
		Speech.say(person, Texts.pick("WITNESS_UNHEARD"), UNHEARD_TIME)


func _finish() -> void:
	_enter(State.WATCHING)
	_let_go()


func _abort() -> void:
	var was := state
	_enter(State.WATCHING)
	if was == State.UNHEARD:
		Events.alarm_cleared.emit()
