class_name CallOut
extends Node
## Iemand aanspreken met Q. Hij blijft even staan en kijkt je aan.

const RANGE := 5.0
const HOLD_TIME := 2.5
const COOLDOWN := 6.0
const PRIORITY := 5
## Hoe ruim "voor je" is: 0 is een halve cirkel, 1 alleen recht vooruit.
const FRONT := 0.2
const LINES: Array[String] = [
	"Ik noteer even iets.",
	"Blijft u vooral uzelf.",
	"Dit telt niet mee. Voorlopig.",
	"Kunt u uw functie omschrijven? Kort graag.",
	"Let niet op mij. Ik let op u.",
	"Met hoeveel mensen doet u dit? En zonder u?",
	"Mooi. Precies zoals het in het rapport staat.",
	"Heeft u een momentje? Dank u, dat was het.",
]

## Wie nu wordt opgehouden, of null.
var listener: Person
var cooldown_left: float = 0.0

var _hold_left: float = 0.0
var _last_line: int = -1
var _previous_action: CharacterLook.Action
var _previous_angle: float

@onready var _player: Consultant = get_parent()


func _exit_tree() -> void:
	let_go()


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	if listener != null:
		_hold(delta)
	elif _player.is_active() and not _player.pencil.is_working() and cooldown_left == 0.0 \
			and Input.is_action_just_pressed("call_out"):
		_call_nearest()


## Laat hem gaan. Het dagritme pakt hem daarna zelf weer op.
func let_go() -> void:
	if listener == null:
		return
	var person := listener
	_forget()
	if person.controller != self:
		return
	if not person.health.is_dead:
		person.act(_previous_action)
		if not person.is_seated:
			person.face(_previous_angle)
	person.release_control(self)


func _call_nearest() -> void:
	var people := _people_in_front()
	people.sort_custom(func(a: Person, b: Person) -> bool:
		return _distance_to(a) < _distance_to(b))
	for person in people:
		# Wie in paniek is, luistert niet; dan de volgende.
		if person.take_control(self, PRIORITY):
			_start(person)
			return


func _start(person: Person) -> void:
	listener = person
	_hold_left = HOLD_TIME
	cooldown_left = COOLDOWN
	person.control_changed.connect(_on_control_changed)
	person.tree_exiting.connect(_forget)
	_previous_action = _resting_action(person)
	_previous_angle = person.rotation.y
	person.stop()
	person.act(CharacterLook.Action.SIT if person.is_seated else CharacterLook.Action.IDLE)

	if _player.notebook != null:
		_player.notebook.note(person, true)
	_last_line = (_last_line + randi_range(1, LINES.size() - 1)) % LINES.size()
	get_tree().call_group("office_hud", "say", _player, LINES[_last_line])
	Sfx.play(self, &"question", _player.global_position, -14.0, 0.8)


## Waar hij na afloop mee verdergaat. Zittend alleen iets wat zittend kan, anders
## staat hij ervoor op.
func _resting_action(person: Person) -> CharacterLook.Action:
	var action := person.look.action
	if person.is_seated:
		return action if action in CharacterLook.SEATED else CharacterLook.Action.SIT
	if person.look.is_busy() or action in [CharacterLook.Action.WALK, CharacterLook.Action.RUN]:
		return CharacterLook.Action.IDLE
	return action


func _hold(delta: float) -> void:
	_hold_left -= delta
	if _hold_left <= 0.0 or listener.health.is_dead:
		let_go()
		return
	if listener.is_seated:
		return
	var offset := _player.global_position - listener.global_position
	listener.face(atan2(-offset.x, -offset.z))


func _on_control_changed(holder: Object) -> void:
	if holder != self:
		_forget()


## Vergeet hem zonder nog iets aan hem te veranderen.
func _forget() -> void:
	if listener == null:
		return
	listener.control_changed.disconnect(_on_control_changed)
	listener.tree_exiting.disconnect(_forget)
	listener = null


func _people_in_front() -> Array[Person]:
	var result: Array[Person] = []
	for node in get_tree().get_nodes_in_group("staff"):
		var person := node as Person
		if person == null or person.health.is_dead or person.is_slipping() \
				or person.is_changing_seat():
			continue
		var offset := person.global_position - _player.global_position
		offset.y = 0.0
		if offset.length() <= RANGE and offset.normalized().dot(-_player.global_basis.z) >= FRONT \
				and not Reach.is_blocked(_player, person.global_position):
			result.append(person)
	return result


func _distance_to(person: Person) -> float:
	return Reach.flat_distance(_player.global_position, person.global_position)
