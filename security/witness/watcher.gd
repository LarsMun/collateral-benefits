class_name Watcher
extends Node3D
## Base for whoever can catch the player: looking, suspicion and being startled by
## a body. Hang a Witness or GuardDuty as child under a Person.

const SIGHT_RANGE := 9.0
const SIGHT_ANGLE := Person.SIGHT_ANGLE
## Just below the 1.3 m walls and just above the 1.2 m desk partitions.
const EYE_HEIGHT := 1.25
const SIGHT_BLOCKERS := 1 | 4 # world, props
## Time to full suspicion, close by and at the greatest distance.
const NOTICE_NEAR := 0.3
const NOTICE_FAR := 0.6
const FORGET_TIME := 1.0
const NERVOUS_FACTOR := 0.65
const FRIGHT_PRIORITY := 20
const SHOCK_TIME := 1.2
const LOOK_INTERVAL := 0.25
## Waking a colleague.
const HELP_DISTANCE := 1.3
const HELP_TIME := 1.1
## If he still has not got there by then, he leaves him lying.
const HELP_PATIENCE := 20.0
## Restricted area: this long he watches it, and this long the player may still leave.
const TRESPASS_TIME := 1.5
const LEAVE_TIME := 5.0
## This close a knife in the player's hand stands out.
const BLADE_RANGE := 6.0

## 0 is nothing wrong, 1 is certain.
var suspicion: float = 0.0
## Has already seen a body and so pays closer attention.
var nervous: bool = false
## Where he saw the player sabotage.
var seen_at: Vector3
## He has already sent the player out of a restricted area once. He does that once.
var has_warned: bool = false
## The same for a knife, scissors or screwdriver in his hand.
var has_warned_blade: bool = false

## Does he know who did it? Whoever only found a body or blood does not.
var knows_culprit: bool = false
## Saw the player do something himself. Stays so until he dies or lets himself
## be reassured; as long as he lives, he counts as a witness.
var saw_player: bool = false

var _saboteur: Node3D
## What the player does is violence, not sabotage. Then his Fighter reacts.
var _is_attack: bool = false
## This long the player may still leave after the warning. Above zero he keeps watching.
var _leave_left: float = 0.0
var _shock_left: float = 0.0
var _look_left: float = randf() * LOOK_INTERVAL
## Unconscious colleague he is walking to, or null.
var _sleeper: Person
var _help_time: float = 0.0
var _help_left: float = 0.0
## Blood he has found and is now examining, or null.
var _blood: BloodInquiry
## He could not get there.
var _given_up: Dictionary[Person, bool] = {}
var _dead_seen: Dictionary[Person, bool] = {}
var _normal_speed: float = NAN
## What his senses make him feel, apart from what the subclass does (that is self).
var _senses := RefCounted.new()

@onready var person: Person = get_parent()
@onready var mark := SuspicionMark.new()


## Gives someone the component his role names.
static func attach_to(someone: Person) -> Watcher:
	var script: Script = someone.profile.role.watcher if someone.profile != null else null
	var watcher: Watcher = script.new() if script != null else Witness.new()
	watcher.name = (script.get_global_name() if script != null else &"Witness")
	someone.add_child(watcher)
	return watcher


static func of(someone: Person) -> Watcher:
	for child in someone.get_children():
		if child is Watcher:
			return child
	return null


func _ready() -> void:
	add_to_group("watchers")
	add_child(mark)
	person.health.died.connect(_on_died)
	Events.sabotage_started.connect(_on_sabotage_started)
	Events.sabotage_stopped.connect(_on_sabotage_stopped)
	Events.sabotage_performed.connect(_on_sabotage_performed)


func _physics_process(delta: float) -> void:
	if person.is_staggering():
		return # he gets control back shortly
	if person.is_helpless():
		_sleeper = null
		_blood = null
		_leave_left = 0.0
		suspicion = 0.0
		mark.display(0.0, false, saw_player and not person.health.is_dead and not person.is_hidden)
		if _shock_left > 0.0 or _is_busy():
			_shock_left = 0.0
			_restore_speed()
			_abort()
		return
	if (_shock_left > 0.0 or _is_busy()) and person.controller != self:
		_shock_left = 0.0
		_restore_speed()
		_abort()
	if _leave_left > 0.0 and (person.controller != self or _is_busy()):
		_leave_left = 0.0
	if _shock_left > 0.0:
		_shock_left -= delta
		if _shock_left <= 0.0 and not _is_busy():
			_let_go()
	elif _is_busy():
		_sleeper = null
		_blood = null
		_act(delta)
	elif _blood != null:
		_study_blood(delta)
	elif _leave_left > 0.0:
		_watch(delta)
		_wait_for_leaving(delta)
	else:
		_help(delta)
		_watch(delta)
	_look_for_dead(delta)
	person.feel(_senses, Person.State.UNEASY if suspicion > 0.0 else Person.State.CALM)
	mark.position.y = 1.85 if person.is_seated else 2.3
	mark.display(suspicion, _is_alert() or _is_fighting(), saw_player)


# --- For the subclasses ---

## Is he busy raising the alarm or hunting? Then he does not notice anything new.
func _is_busy() -> bool:
	return false


func _is_alert() -> bool:
	return false


## Every step while he is busy.
func _act(_delta: float) -> void:
	pass


## Full suspicion. Returns false if he cannot do anything with it now.
func _on_noticed(_player: Node3D) -> bool:
	return true


## He has examined blood and is going to do something about it. seen_at is that place.
func _on_blood_found() -> void:
	pass


## Something else controls him now, or he is dead: stop what you were doing.
func _abort() -> void:
	pass


# --- Looking ---

func can_see(body: Node3D, reach: float = SIGHT_RANGE, angle: float = SIGHT_ANGLE) -> bool:
	var offset := _flat(body.global_position - global_position)
	if offset.length() > reach:
		return false
	if offset.length() > 0.05 \
			and _flat(-person.global_basis.z).angle_to(offset) > deg_to_rad(angle / 2.0):
		return false
	return _is_clear(body)


## Clear line of sight at eye height. Low furniture is below it.
func _is_clear(body: Node3D) -> bool:
	var eye := Vector3.UP * EYE_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(
			person.global_position + eye, body.global_position + eye, SIGHT_BLOCKERS)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_same_room(body: Node3D) -> bool:
	return Room.at(get_tree(), person.global_position) \
			== Room.at(get_tree(), body.global_position)


func _distance_to(body: Node3D) -> float:
	return _flat(body.global_position - person.global_position).length()


## The living player, or null.
func _player() -> Node3D:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	var health := Health.of(player)
	return null if health and health.is_dead else player


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func remember_player() -> void:
	if not saw_player and not person.is_helpless():
		saw_player = true
		PeopleEvents.player_recognised.emit(person)


# --- Suspicion ---

## Is he already reacting to violence? Then there is nothing left to discover.
func _is_fighting() -> bool:
	return person.state == Person.State.FIGHTING


## Does he see the player aiming or winding up now?
func sees_threat() -> bool:
	return _is_attack and is_instance_valid(_saboteur) and _sees_sabotage(_saboteur)


func _watch(delta: float) -> void:
	if _is_fighting():
		suspicion = 0.0
		return
	if is_instance_valid(_saboteur) and _sees_sabotage(_saboteur):
		var time := lerpf(NOTICE_NEAR, NOTICE_FAR, _distance_to(_saboteur) / SIGHT_RANGE)
		time *= Nerves.NOTICE_FACTORS[Nerves.level_of(get_tree())]
		if nervous:
			time *= NERVOUS_FACTOR
		suspicion = minf(suspicion + delta / time, 1.0)
		if suspicion >= 1.0:
			remember_player()
			_notice(_saboteur)
		return
	var player := _player()
	if player != null and _sees_offence(player):
		if _leave_left > 0.0:
			suspicion = 1.0 - _leave_left / LEAVE_TIME
			return
		suspicion = minf(suspicion + delta / TRESPASS_TIME, 1.0)
		if suspicion >= 1.0 and (has_warned if _is_trespassing(player) else has_warned_blade):
			_notice(player)
		elif suspicion >= 1.0:
			_warn(player)
	else:
		suspicion = maxf(suspicion - delta / FORGET_TIME, 0.0)


func _sees_sabotage(actor: Node3D) -> bool:
	return (_in_same_room(actor) or _is_trespassing(actor)) and can_see(actor)


## In a restricted area, looking through the doorway counts too.
func _sees_trespassing(player: Node3D) -> bool:
	return _is_trespassing(player) and can_see(player)


## A knife out in the open. Whoever puts it away was only briefly working with it.
func _shows_blade(player: Node3D) -> bool:
	return player is PlayerBody and (player as PlayerBody).shows_blade()


func _is_offending(player: Node3D) -> bool:
	return _is_trespassing(player) or _shows_blade(player)


func _sees_offence(player: Node3D) -> bool:
	return _sees_trespassing(player) \
			or _shows_blade(player) and _in_same_room(player) and can_see(player, BLADE_RANGE)


func _is_trespassing(body: Node3D) -> bool:
	return RestrictedArea.at(get_tree(), body.global_position) != null


## The first time it stays at a warning. He stands watching whether the
## player really leaves.
func _warn(player: Node3D) -> void:
	if person.is_changing_seat() or not person.take_control(self, FRIGHT_PRIORITY):
		return
	var is_blade := not _is_trespassing(player)
	if is_blade:
		has_warned_blade = true
	else:
		has_warned = true
	_sleeper = null
	_leave_left = LEAVE_TIME
	suspicion = 0.0
	person.stop()
	person.is_seated = false
	person.act(CharacterLook.Action.TALK)
	_face(player.global_position)
	Sfx.play(self, &"question", global_position, -8.0)
	Speech.say(person, Texts.pick("WITNESS_BLADE") if is_blade else Texts.one("WITNESS_TRESPASS"), 3.0)


func _wait_for_leaving(delta: float) -> void:
	if _leave_left <= 0.0 or _shock_left > 0.0 or _is_busy():
		return # just saw something worse
	_leave_left -= delta
	var player := _player()
	if player == null or not _is_offending(player):
		_leave_left = 0.0
		suspicion = 0.0
		Speech.say(person, Texts.one("WITNESS_LEFT" if not has_warned_blade else "WITNESS_BLADE_GONE"))
		_let_go()
		return
	if can_see(player):
		_face(player.global_position)
	if _leave_left <= 0.0:
		if can_see(player):
			_notice(player)
		else:
			_let_go() # if he meets him again, he raises the alarm


func _notice(actor: Node3D) -> void:
	seen_at = actor.global_position
	var fighter := Fighter.of(person)
	if _is_attack and fighter != null and fighter.see_attack(actor):
		suspicion = 0.0
	elif _on_noticed(actor):
		_sleeper = null
		_leave_left = 0.0
		suspicion = 0.0


func _on_sabotage_started(sabotage: Sabotage, actor: Node3D) -> void:
	if sabotage.is_innocent():
		return
	if actor.is_in_group("player"):
		_saboteur = actor
		_is_attack = Fighter.is_attack(sabotage)


func _on_sabotage_stopped(_sabotage: Sabotage, actor: Node3D) -> void:
	if actor == _saboteur:
		_saboteur = null


## Whoever sees the last action knows enough.
func _on_sabotage_performed(sabotage: Sabotage, actor: Node3D) -> void:
	_saboteur = null
	_is_attack = Fighter.is_attack(sabotage)
	if actor == null or not actor.is_in_group("player") or person.is_helpless():
		return
	if not _sees_sabotage(actor):
		return
	remember_player()
	if _shock_left <= 0.0 and not _is_busy():
		_notice(actor)


# --- Bodies ---

## A body is an accident: a brief fright and carry on, but on his guard.
func _look_for_dead(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = LOOK_INTERVAL
	for other: Person in get_tree().get_nodes_in_group("people"):
		if other.is_unconscious():
			_consider_helping(other)
			continue
		if not other.health.is_dead or other.is_hidden or _dead_seen.has(other):
			continue
		if not _in_same_room(other) or not can_see(other):
			continue
		if not other.has_meta(&"unsettled"):
			other.set_meta(&"unsettled", true)
			if other.was_attacked():
				Nerves.raise(get_tree(), 1.0)
			else:
				Nerves.raise(get_tree(), 0.25, Nerves.ACCIDENT_LIMIT)
		if _is_murder(other):
			# No accident. As long as he is doing something else, he does not remember it yet.
			if _shock_left > 0.0 or _is_busy():
				continue
			seen_at = other.global_position
			if not _on_murder_found(other):
				continue
		_dead_seen[other] = true
		nervous = true
		if _shock_left <= 0.0 and not _is_busy() and person.take_control(self, FRIGHT_PRIORITY):
			_startle(other.global_position)
			_shock_left = SHOCK_TIME
			# Only the first one screams, otherwise the whole department screams at once.
			if not other.has_meta(&"found"):
				other.set_meta(&"found", true)
				Sfx.play(self, &"scream", global_position, -10.0)
	_look_for_blood()


## By an attack, and nobody has told security yet.
static func _is_murder(body: Person) -> bool:
	return body.was_attacked() and not body.has_meta(&"reported")


## He finds someone who did not fall in an accident. seen_at is that place.
## False if he cannot do anything with it now.
func _on_murder_found(_body: Person) -> bool:
	return true


# --- Blood ---

func _look_for_blood() -> void:
	if _blood != null or _sleeper != null or _shock_left > 0.0 or _leave_left > 0.0 or _is_busy():
		return
	if person.profile != null and person.profile.role.mops_blood:
		return # see BloodDuty
	for stain: Stain in get_tree().get_nodes_in_group("stains"):
		# A spatter only stands out close up, a pool from far away.
		var reach := clampf(2.5 + stain.size * 6.0, 2.5, SIGHT_RANGE)
		if not stain.is_suspicious or stain.has_meta(&"found") \
				or not _in_same_room(stain) or not can_see(stain, reach):
			continue
		if person.is_changing_seat() or not person.take_control(self, FRIGHT_PRIORITY):
			return
		_blood = BloodInquiry.find(get_tree(), person, stain)
		nervous = true
		Nerves.raise(get_tree(), 0.6)
		_startle(stain.global_position)
		Sfx.play(self, &"question", global_position, -6.0)
		Speech.say(person, Texts.pick("WITNESS_BLOOD"), 2.2)
		return


func _study_blood(delta: float) -> void:
	if person.controller != self:
		_blood = null
	elif _blood.update(delta):
		seen_at = _blood.last_point()
		_blood = null
		_on_blood_found()
		if not _is_busy():
			_let_go()


# --- Waking up ---

func _consider_helping(other: Person) -> void:
	if _sleeper != null or _blood != null or _leave_left > 0.0 or other == person or other.is_hidden or _shock_left > 0.0 or _is_busy() \
			or _given_up.has(other) or _someone_helps(other) \
			or not _in_same_room(other) or not can_see(other):
		return
	if person.take_control(self, FRIGHT_PRIORITY):
		Nerves.raise(get_tree(), 0.3)
		_sleeper = other
		_help_time = 0.0
		_help_left = HELP_TIME
		person.walk_to(_lying_place(other))


func _someone_helps(other: Person) -> bool:
	return get_tree().get_nodes_in_group("watchers").any(
			func(watcher: Watcher) -> bool: return watcher._sleeper == other)


func _help(delta: float) -> void:
	if _sleeper == null:
		return
	if person.controller != self:
		_sleeper = null # something else has him: touch nothing more
		return
	if not is_instance_valid(_sleeper) or not _sleeper.is_unconscious() or _sleeper.is_hidden:
		_stop_helping()
		return
	var place := _lying_place(_sleeper)
	_help_time += delta
	if _flat(place - person.global_position).length() > HELP_DISTANCE:
		_help_left = HELP_TIME
		if _help_time > HELP_PATIENCE:
			_given_up[_sleeper] = true
			_stop_helping()
		elif not person.is_changing_seat() and (not person.is_walking or person.agent.target_position.distance_to(place) > 0.4):
			person.walk_to(place)
		return
	if person.is_walking or _help_left == HELP_TIME:
		person.act(CharacterLook.Action.TALK)
		_face(place)
		Speech.say(person, Texts.one("WITNESS_HELP"))
	_help_left -= delta
	if _help_left <= 0.0:
		var woken := _sleeper
		_stop_helping()
		woken.wake()


func _stop_helping() -> void:
	_sleeper = null
	_let_go()


## The centre of someone lying down.
func _lying_place(other: Person) -> Vector3:
	var hips := other.look.bone_position("Hips")
	return Vector3(hips.x, other.global_position.y, hips.z)


# --- Control ---

func _startle(at: Vector3) -> void:
	person.is_seated = false
	person.act(CharacterLook.Action.STARTLE)
	_face(at)


func _face(at: Vector3) -> void:
	var offset := at - person.global_position
	person.face(atan2(-offset.x, -offset.z))


func _run_to(point: Vector3, speed: float) -> void:
	if is_nan(_normal_speed):
		_normal_speed = person.walk_speed
	person.walk_speed = speed
	person.walk_to(point)


func _restore_speed() -> void:
	if not is_nan(_normal_speed):
		person.walk_speed = _normal_speed
		_normal_speed = NAN


func _let_go() -> void:
	person.stop()
	person.act(CharacterLook.Action.IDLE)
	_restore_speed()
	person.release_control(self)


func _on_died() -> void:
	suspicion = 0.0
	_blood = null
	_leave_left = 0.0
	_shock_left = 0.0
	_abort()
	mark.display(0.0, false)
