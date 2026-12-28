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
## Een collega wakker maken.
const HELP_DISTANCE := 1.3
const HELP_TIME := 1.1
## Komt hij er dan nog niet, dan laat hij hem liggen.
const HELP_PATIENCE := 20.0
## Verboden gebied: zo lang kijkt hij het aan, en zo lang mag de speler nog weg.
const TRESPASS_TIME := 1.5
const LEAVE_TIME := 5.0
## Zo dichtbij valt een mes in de hand van de speler op.
const BLADE_RANGE := 6.0

## 0 is niets aan de hand, 1 is zeker weten.
var suspicion: float = 0.0
## Heeft al een dode gezien en let daarom beter op.
var nervous: bool = false
## Waar hij de speler zag saboteren.
var seen_at: Vector3
## Hij heeft de speler al eens uit verboden gebied gestuurd. Dat doet hij één keer.
var has_warned: bool = false
## Hetzelfde voor een mes, schaar of schroevendraaier in zijn hand.
var has_warned_blade: bool = false

## Weet hij wie het deed? Wie alleen een lichaam of bloed vond, weet dat niet.
var knows_culprit: bool = false
## Heeft de speler zelf iets zien doen. Blijft zo tot hij sterft of zich laat
## geruststellen; zolang hij leeft, telt hij als getuige.
var saw_player: bool = false

var _saboteur: Node3D
## Wat de speler doet is geweld, geen sabotage. Dan reageert zijn Fighter.
var _is_attack: bool = false
## Zo lang mag de speler na de waarschuwing nog weg. Boven nul blijft hij kijken.
var _leave_left: float = 0.0
var _shock_left: float = 0.0
var _look_left: float = randf() * LOOK_INTERVAL
## Bewusteloze collega waar hij heen loopt, of null.
var _sleeper: Person
var _help_time: float = 0.0
var _help_left: float = 0.0
## Bloed dat hij heeft gevonden en nu bekijkt, of null.
var _blood: BloodInquiry
## Daar kon hij niet bij komen.
var _given_up: Dictionary[Person, bool] = {}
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
	add_to_group("watchers")
	add_child(mark)
	person.health.died.connect(_on_died)
	Events.sabotage_started.connect(_on_sabotage_started)
	Events.sabotage_stopped.connect(_on_sabotage_stopped)
	Events.sabotage_performed.connect(_on_sabotage_performed)


func _physics_process(delta: float) -> void:
	if person.is_staggering():
		return # hij krijgt de besturing zo terug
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
	mark.position.y = 1.85 if person.is_seated else 2.3
	mark.display(suspicion, _is_alert() or _is_fighting(), saw_player)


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


## Hij heeft bloed bekeken en gaat er iets mee doen. seen_at is die plek.
func _on_blood_found() -> void:
	pass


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


## De levende speler, of null.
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
		Events.player_recognised.emit(person)


# --- Verdenking ---

## Reageert hij al op geweld? Dan valt er niets meer te ontdekken.
func _is_fighting() -> bool:
	var fighter := Fighter.of(person)
	return fighter != null and fighter.is_active()


## Ziet hij de speler nu mikken of uithalen?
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


## In verboden gebied telt ook wie door het deurgat kijkt.
func _sees_trespassing(player: Node3D) -> bool:
	return _is_trespassing(player) and can_see(player)


## Een mes open en bloot. Wie het wegstopt, was er alleen maar even mee aan het werk.
func _shows_blade(player: Node3D) -> bool:
	return player is Consultant and (player as Consultant).fight.shows_blade()


func _is_offending(player: Node3D) -> bool:
	return _is_trespassing(player) or _shows_blade(player)


func _sees_offence(player: Node3D) -> bool:
	return _sees_trespassing(player) \
			or _shows_blade(player) and _in_same_room(player) and can_see(player, BLADE_RANGE)


func _is_trespassing(body: Node3D) -> bool:
	return RestrictedArea.at(get_tree(), body.global_position) != null


## De eerste keer blijft het bij een waarschuwing. Hij blijft staan kijken of de
## speler ook echt gaat.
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
		return # net iets ergers gezien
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
			_let_go() # komt hij hem weer tegen, dan slaat hij alarm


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


## Wie de laatste handeling ziet, weet genoeg.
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


# --- Doden ---

## Een dode is een ongeval: even schrikken en weer door, maar wel op zijn hoede.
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
			# Geen ongeval. Zolang hij iets anders doet, onthoudt hij het nog niet.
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
			# Alleen de eerste gilt, anders gilt de hele afdeling tegelijk.
			if not other.has_meta(&"found"):
				other.set_meta(&"found", true)
				Sfx.play(self, &"scream", global_position, -10.0)
	_look_for_blood()


## Door een aanval, en nog niemand heeft het de bewaking verteld.
static func _is_murder(body: Person) -> bool:
	return body.was_attacked() and not body.has_meta(&"reported")


## Hij vindt iemand die niet door een ongeval is gevallen. seen_at is die plek.
## Onwaar als hij er nu niets mee kan.
func _on_murder_found(_body: Person) -> bool:
	return true


# --- Bloed ---

func _look_for_blood() -> void:
	if _blood != null or _sleeper != null or _shock_left > 0.0 or _leave_left > 0.0 or _is_busy():
		return
	if person.profile != null and person.profile.job == StaffProfile.Job.CLEANER:
		return # zie BloodDuty
	for stain: Stain in get_tree().get_nodes_in_group("stains"):
		# Een spetter valt pas van dichtbij op, een plas van ver.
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


# --- Wakker maken ---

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
		_sleeper = null # iets anders heeft hem: niets meer aanraken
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


## Het midden van iemand die ligt.
func _lying_place(other: Person) -> Vector3:
	var hips := other.look.bone_position("Hips")
	return Vector3(hips.x, other.global_position.y, hips.z)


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
	_blood = null
	_leave_left = 0.0
	_shock_left = 0.0
	_abort()
	mark.display(0.0, false)
