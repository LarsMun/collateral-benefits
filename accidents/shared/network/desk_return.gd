class_name DeskReturn
extends Node
## Brings someone straight back to his desk after searching and makes him
## plug himself back in. If he loses control on the way (alarm, fright,
## knock-out), this waits and he then carries on where he was.

## He has plugged himself in.
signal plugged_in
## It is over, successful or not. Also follows if he died on the way.
signal finished

## Same as Gathering: above the routine, below fire alarm and accident.
const PRIORITY := 6
## Catching his breath for a moment before he grabs the cable.
const SETTLE_TIME := 0.4
## If he does not manage it for this long, it is over. Only counts while he is free.
const GIVE_UP_TIME := 50.0
const TRIES := 3

var speed: float = 2.2

var _person: Person
var _desk: Workstation
var _normal_speed: float
var _is_held: bool = false
var _left: float = 0.0
## How long he has been sitting, or negative if he is not sitting yet.
var _seated: float = -1.0
var _is_plugged: bool = false
var _still: float = 0.0
var _last_position: Vector3
var _tries: int = 0


func start(person: Person, desk: Workstation) -> void:
	_person = person
	_desk = desk
	_left = GIVE_UP_TIME
	_is_held = false
	_seated = -1.0
	_is_plugged = false
	_tries = 0
	_person.control_changed.connect(_on_control_changed)
	_take()


func is_active() -> bool:
	return _desk != null


## Can he still sit there? Not with a broken chair, or with someone else in it.
static func is_usable(desk: Workstation) -> bool:
	for part: String in ["Chair", "Computer"]:
		if desk.get_node(part).is_in_group("broken"):
			return false
	return not desk.get_tree().get_nodes_in_group("people").any(func(body: Node) -> bool:
		return body is Person and body.is_helpless() and _flat(body.global_position - desk.global_position) < 1.2)


func _physics_process(delta: float) -> void:
	if _desk == null:
		return
	if not is_instance_valid(_person) or _person.health.is_dead:
		_finish()
		return
	if not _is_held:
		_take()
		return
	_left -= delta
	if _left <= 0.0 or not is_usable(_desk):
		_finish()
	elif _person.is_seated:
		_sit(delta)
	elif not _person.is_changing_seat() and not _person.look.is_busy():
		_seated = -1.0
		_walk(delta)


func _take() -> void:
	if _person.is_helpless() or not _person.take_control(self, PRIORITY):
		return
	# Whoever loses him has already reset his normal pace by now.
	_normal_speed = _person.walk_speed
	_is_held = true
	_still = 0.0
	_person.walk_speed = speed * randf_range(0.95, 1.05)
	_person.sit_down(_desk.occupy(), CharacterLook.Action.SIT)


func _walk(delta: float) -> void:
	if not _person.is_walking:
		_person.sit_down(_desk.occupy(), CharacterLook.Action.SIT)
	_still += delta
	if _person.global_position.distance_to(_last_position) > 0.3:
		_last_position = _person.global_position
		_still = 0.0
	elif _still > Gathering.STUCK_SECONDS:
		_still = 0.0
		_tries += 1
		if _tries >= TRIES:
			_finish()
			return
		_person.shift_to(_person.nearest_walkable(_person.global_position))


## Sitting, reaching for the cable, click, and back to work.
func _sit(delta: float) -> void:
	var before := _seated
	_seated = maxf(_seated, 0.0) + delta
	if before < SETTLE_TIME and _seated >= SETTLE_TIME:
		ShockClips.play(_person.look, ShockClips.PLUG_IN, 0.2)
		Speech.say(_person, Texts.pick("NETWORK_BACK"), 2.2)
	if not _is_plugged and _seated >= SETTLE_TIME + ShockClips.PLUG_CLICK:
		_is_plugged = true
		plugged_in.emit()
	if _seated >= SETTLE_TIME + ShockClips.PLUG_TIME:
		_finish()


func _finish() -> void:
	var person: Variant = _person
	var is_working := _is_plugged and is_usable(_desk)
	_person = null
	_desk = null
	if is_instance_valid(person):
		person.control_changed.disconnect(_on_control_changed)
		if _is_held and not person.health.is_dead:
			person.walk_speed = _normal_speed
			ShockClips.finish(person.look, ShockClips.PLUG_IN)
			person.release_control(self)
			# Straight to work, otherwise he gets coffee first.
			var routine := Routine.of(person)
			if routine != null and is_working:
				routine.start_at_base()
	_is_held = false
	finished.emit()


func _on_control_changed(holder: Object) -> void:
	if holder == self or not _is_held:
		return
	_is_held = false
	_seated = -1.0
	_person.walk_speed = _normal_speed
	ShockClips.finish(_person.look, ShockClips.PLUG_IN)


static func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()
