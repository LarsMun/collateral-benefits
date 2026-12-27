class_name Watcher
extends Node3D
## Basis voor wie de speler kan betrappen: kijken, verdenking en schrikken van
## een dode. Hang een Witness of GuardDuty als child onder een Person.

const SIGHT_RANGE := 9.0
const SIGHT_ANGLE := 110.0
## Net onder de muren van 1,3 m en net boven de bureauschotten van 1,2 m.
const EYE_HEIGHT := 1.25
const SIGHT_BLOCKERS := 1 | 4 # world, props
## Tijd tot volle verdenking, vlakbij en op de grootste afstand.
const NOTICE_NEAR := 0.3
const NOTICE_FAR := 0.6
const FORGET_TIME := 1.0
const NERVOUS_FACTOR := 0.65
const FRIGHT_PRIORITY := 20
const SHOCK_TIME := 1.2
const LOOK_INTERVAL := 0.25

## 0 is niets aan de hand, 1 is zeker weten.
var suspicion: float = 0.0
## Heeft al een dode gezien en let daarom beter op.
var nervous: bool = false
## Waar hij de speler zag saboteren.
var seen_at: Vector3

var _saboteur: Node3D
var _shock_left: float = 0.0
var _look_left: float = randf() * LOOK_INTERVAL
var _dead_seen: Dictionary[Person, bool] = {}
var _normal_speed: float = NAN

@onready var person: Person = get_parent()
@onready var mark := SuspicionMark.new()


## Geeft iemand het onderdeel dat bij zijn functie past.
static func attach_to(someone: Person) -> Watcher:
	var is_guard := someone.profile != null and someone.profile.job == StaffProfile.Job.GUARD
	var watcher: Watcher = GuardDuty.new() if is_guard else Witness.new()
	watcher.name = "GuardDuty" if is_guard else "Witness"
	someone.add_child(watcher)
	return watcher


static func of(someone: Person) -> Watcher:
	for child in someone.get_children():
		if child is Watcher:
			return child
	return null


func _ready() -> void:
	add_child(mark)
	person.health.died.connect(_on_died)
	Events.sabotage_started.connect(_on_sabotage_started)
	Events.sabotage_stopped.connect(_on_sabotage_stopped)
	Events.sabotage_performed.connect(_on_sabotage_performed)


func _physics_process(delta: float) -> void:
	if person.health.is_dead:
		return
	if (_shock_left > 0.0 or _is_busy()) and person.controller != self:
		_shock_left = 0.0
		_restore_speed()
		_abort()
	if _shock_left > 0.0:
		_shock_left -= delta
		if _shock_left <= 0.0 and not _is_busy():
			_let_go()
	elif _is_busy():
		_act(delta)
	else:
		_watch(delta)
	_look_for_dead(delta)
	mark.position.y = 1.85 if person.is_seated else 2.3
	mark.display(suspicion, _is_alert())


# --- Voor de subklassen ---

## Is hij bezig met alarm slaan of jagen? Dan let hij niet op iets nieuws.
func _is_busy() -> bool:
	return false


func _is_alert() -> bool:
	return false


## Elke stap zolang hij bezig is.
func _act(_delta: float) -> void:
	pass


## Volle verdenking. Geeft false als hij er nu niets mee kan.
func _on_noticed(_player: Node3D) -> bool:
	return true


## Iets anders bestuurt hem nu, of hij is dood: stop waar je mee bezig was.
func _abort() -> void:
	pass


# --- Kijken ---

func can_see(body: Node3D, reach: float = SIGHT_RANGE, angle: float = SIGHT_ANGLE) -> bool:
	var offset := _flat(body.global_position - global_position)
	if offset.length() > reach:
		return false
	if offset.length() > 0.05 \
			and _flat(-person.global_basis.z).angle_to(offset) > deg_to_rad(angle / 2.0):
		return false
	return _is_clear(body)


## Vrije zichtlijn op ooghoogte. Lage meubels zitten daaronder.
func _is_clear(body: Node3D) -> bool:
	var eye := Vector3.UP * EYE_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(
			person.global_position + eye, body.global_position + eye, SIGHT_BLOCKERS)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_same_room(body: Node3D) -> bool:
	return OfficeRoom.at(get_tree(), person.global_position) \
			== OfficeRoom.at(get_tree(), body.global_position)


func _distance_to(body: Node3D) -> float:
	return _flat(body.global_position - person.global_position).length()


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


# --- Verdenking ---

func _watch(delta: float) -> void:
	if is_instance_valid(_saboteur) and _sees_sabotage(_saboteur):
		var time := lerpf(NOTICE_NEAR, NOTICE_FAR, _distance_to(_saboteur) / SIGHT_RANGE)
		if nervous:
			time *= NERVOUS_FACTOR
		suspicion = minf(suspicion + delta / time, 1.0)
		if suspicion >= 1.0:
			_notice(_saboteur)
	else:
		suspicion = maxf(suspicion - delta / FORGET_TIME, 0.0)


func _sees_sabotage(actor: Node3D) -> bool:
	return _in_same_room(actor) and can_see(actor)


func _notice(actor: Node3D) -> void:
	seen_at = actor.global_position
	if _on_noticed(actor):
		suspicion = 0.0


func _on_sabotage_started(_sabotage: Sabotage, actor: Node3D) -> void:
	if actor.is_in_group("player"):
		_saboteur = actor


func _on_sabotage_stopped(_sabotage: Sabotage, actor: Node3D) -> void:
	if actor == _saboteur:
		_saboteur = null


## Wie de laatste handeling ziet, weet genoeg.
func _on_sabotage_performed(_sabotage: Sabotage, actor: Node3D) -> void:
	_saboteur = null
	if actor == null or not actor.is_in_group("player") or person.health.is_dead:
		return
	if _shock_left <= 0.0 and not _is_busy() and _sees_sabotage(actor):
		_notice(actor)


# --- Doden ---

## Een dode is een ongeval: even schrikken en weer door, maar wel op zijn hoede.
func _look_for_dead(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0:
		return
	_look_left = LOOK_INTERVAL
	for other: Person in get_tree().get_nodes_in_group("people"):
		if not other.health.is_dead or _dead_seen.has(other):
			continue
		if not _in_same_room(other) or not can_see(other):
			continue
		_dead_seen[other] = true
		nervous = true
		if _shock_left <= 0.0 and not _is_busy() and person.take_control(self, FRIGHT_PRIORITY):
			_startle(other.global_position)
			_shock_left = SHOCK_TIME
			# Alleen de eerste gilt, anders gilt de hele afdeling tegelijk.
			if not other.has_meta(&"found"):
				other.set_meta(&"found", true)
				Sfx.play(self, &"scream", global_position, -10.0)


# --- Besturing ---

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
	_shock_left = 0.0
	_abort()
	mark.display(0.0, false)
