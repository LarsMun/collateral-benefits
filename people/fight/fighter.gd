class_name Fighter
extends Node3D
## What someone does when he sees violence or is hit himself: fetch security,
## throw, hit, freeze or hide. Chance, with a preference per
## personality. At most two fight close up and two throw; guards
## count too and go first. Hang it on a Person with attach_to.

enum State { CALM, SHOCKED, FETCH, LINE_UP, AIM, CLOSE_IN, STRIKE, RECOVER, KEEP_AWAY, HIDE, COWER, FREEZE }
enum Reaction { FLEE, THROW, HIT, FREEZE, HIDE }

## Above fright (20), below staggering (22).
const PRIORITY := 21
## Groups of who is now fighting close up or throwing.
const CLOSE := &"close_attackers"
const THROWERS := &"throwers"
const MAX_CLOSE := 2
const MAX_THROWERS := 2

const HEARING := 3.0
const SIGHT := 11.0
const SIGHT_ANGLE := 160.0
const THROW_NEAR := 3.0
const THROW_FAR := 8.0
const CHEST := 1.15
const RUN_SPEED := 2.7
const REACH := 1.15
## This far he looks for something already lying on the ground.
const PICK_UP_RANGE := 3.0
const SHOUT_TIME := 2.8
## This far he stays away, normally and while the player is aiming.
const SAFE := 3.5
const SAFE_FROM_AIM := 8.0

## Chances of FLEE, THROW, HIT, FREEZE, HIDE.
const USUAL: Array[float] = [0.28, 0.27, 0.2, 0.1, 0.15]
const ODDS: Dictionary[StaffProfile.Personality, Array] = {
	StaffProfile.Personality.PANICKER: [0.9, 0.0, 0.0, 0.04, 0.06],
	StaffProfile.Personality.COFFEE: [0.18, 0.4, 0.27, 0.05, 0.1],
	StaffProfile.Personality.SMOKER: [0.15, 0.25, 0.25, 0.25, 0.1],
	StaffProfile.Personality.TALKER: [0.42, 0.2, 0.13, 0.1, 0.15],
}
const HANDYMAN_ODDS: Array[float] = [0.1, 0.3, 0.5, 0.05, 0.05]
const CLEANER_ODDS: Array[float] = [0.2, 0.25, 0.3, 0.05, 0.2]

## His own step; the Person's state follows: anything but calm is fighting.
var state := State.CALM:
	set(value):
		state = value
		if is_instance_valid(person):
			person.feel(self, Person.State.CALM if value == State.CALM else Person.State.FIGHTING)
## What he chose last.
var reaction := Reaction.FLEE
## For everyone else: how eager he is to fight back.
var nerve: float = randf_range(0.6, 1.4)
var item: ThrownItem

var _timer: float = 0.0
var _patience: float = 0.0
var _unseen: float = 0.0
var _shout_left: float = 0.0
var _turns_left: int = 0
var _goal: Vector3
var _swing: Swing
var _was_hit: bool = false
## The blow just landed: he is still staggering.
var _pending: bool = false
var _normal_speed: float

@onready var person: Person = get_parent()


static func attach_to(someone: Person) -> Fighter:
	var fighter := Fighter.new()
	fighter.name = "Fighter"
	someone.add_child(fighter)
	return fighter


static func of(someone: Person) -> Fighter:
	return someone.get_node_or_null("Fighter") as Fighter


## Who is being fought: the player, as long as he is still in the game.
static func threat(tree: SceneTree) -> Node3D:
	var player := tree.get_first_node_in_group("player") as Node3D
	if player == null:
		return null
	var health := Health.of(player)
	if health != null and health.is_dead:
		return null
	if player is PlayerBody and (not (player as PlayerBody).is_active() or (player as PlayerBody).is_untouchable):
		return null
	return player


## Takes a place as attacker or thrower. False if it is full.
static func claim(someone: Person, role: StringName, is_guard: bool = false) -> bool:
	if someone.is_in_group(role):
		return true
	var tree := someone.get_tree()
	var limit := MAX_CLOSE if role == CLOSE else MAX_THROWERS
	var others := tree.get_nodes_in_group(role)
	if others.size() >= limit and is_guard:
		for other: Person in others:
			var fighter := Fighter.of(other)
			if fighter != null and fighter.state != State.CALM:
				fighter.give_way()
				break
		others = tree.get_nodes_in_group(role)
	if others.size() >= limit:
		return false
	someone.add_to_group(role)
	return true


static func unclaim(someone: Person) -> void:
	for role: StringName in [CLOSE, THROWERS]:
		if someone.is_in_group(role):
			someone.remove_from_group(role)


func _ready() -> void:
	add_to_group("fighters")
	_normal_speed = person.walk_speed
	StaffFightClips.library(person.look.appearance.model) # make now, not in the middle of a fight
	person.health.died.connect(_stop_everything)
	person.knocked_out.connect(_stop_everything)


func is_active() -> bool:
	return state != State.CALM


## Is this action violence? The action says so itself.
static func is_attack(sabotage: Sabotage) -> bool:
	return sabotage != null and sabotage.is_violent()


## Called through the group "fighters" on every blow that hits someone.
func see_blow(victim: Person, blow: Blow) -> void:
	if not is_instance_valid(blow.source) or not blow.source.is_in_group("player"):
		return
	var player := threat(get_tree())
	if player == null or person.is_helpless() or person.is_hidden or person.is_in_accident():
		return
	if victim != person:
		if _notices(victim, player):
			see_attack(player)
		return
	_alert()
	if Watcher.of(person) is GuardDuty:
		(Watcher.of(person) as GuardDuty).fight_back(player)
		return
	_was_hit = true
	_end_action()
	_pending = true
	_enter(State.SHOCKED, randf_range(0.05, 0.35))


## He sees the player attack, hit or miss. False if he cannot do anything with it now.
func see_attack(player: Node3D) -> bool:
	var watcher := Watcher.of(person)
	if threat(get_tree()) == null or person.is_helpless() or person.is_in_accident():
		return false
	if watcher is GuardDuty:
		_alert()
		(watcher as GuardDuty).fight_back(player)
		return true
	if state != State.CALM:
		return true
	if person.state == Person.State.ALARMED or not person.take_control(self, PRIORITY):
		return false
	_alert()
	_was_hit = false
	_pending = false
	person.act(CharacterLook.Action.IDLE)
	_face(player.global_position)
	person.pose(StaffFightClips.FREEZE)
	_enter(State.SHOCKED, randf_range(0.3, 1.0))
	Sfx.play(self, &"exclaim", person.global_position, -8.0)
	if randf() < 0.4:
		_shout("FIGHT_SEEN")
	return true


func _alert() -> void:
	Nerves.raise(get_tree(), 0.12)
	if Watcher.of(person) != null:
		Watcher.of(person).nervous = true
		Watcher.of(person).remember_player()


## A guard is coming: he may have his place.
func give_way() -> void:
	_end_action()
	_enter(State.KEEP_AWAY, randf_range(3.0, 5.0))


## Chooses what he does. Whatever is full or no longer makes sense drops out.
func choose() -> Reaction:
	var odds := _odds()
	var total := 0.0
	for chance in odds:
		total += chance
	var pick := randf() * total
	for i in odds.size():
		pick -= odds[i]
		if pick < 0.0:
			return i as Reaction
	return Reaction.FLEE


func _odds() -> Array[float]:
	var odds: Array[float] = []
	odds.assign(USUAL)
	if person.profile != null:
		match person.profile.job:
			StaffProfile.Job.HANDYMAN: odds.assign(HANDYMAN_ODDS)
			StaffProfile.Job.CLEANER: odds.assign(CLEANER_ODDS)
			_: odds.assign(ODDS.get(person.profile.personality, USUAL))
	var fury := nerve * (1.5 if _was_hit else 1.0)
	odds[Reaction.THROW] *= fury
	odds[Reaction.HIT] *= fury
	if get_tree().get_nodes_in_group(THROWERS).size() >= MAX_THROWERS:
		odds[Reaction.THROW] = 0.0
	if get_tree().get_nodes_in_group(CLOSE).size() >= MAX_CLOSE:
		odds[Reaction.HIT] = 0.0
	if not _should_warn() and not _is_panicker():
		odds[Reaction.FLEE] *= 0.3
	return odds


func _is_panicker() -> bool:
	return person.profile != null and person.profile.personality == StaffProfile.Personality.PANICKER


## Is nobody on the way to security yet?
func _should_warn() -> bool:
	return not GuardDuty.any_active(get_tree()) and not get_tree().get_nodes_in_group("witnesses").any(
			func(witness: Witness) -> bool: return witness.person.state == Person.State.ALARMED)


func _notices(victim: Person, player: Node3D) -> bool:
	var watcher := Watcher.of(person)
	if _distance(player) <= HEARING:
		return true
	return watcher != null and watcher._in_same_room(player) \
			and (watcher.can_see(player, SIGHT, SIGHT_ANGLE) or watcher.can_see(victim, SIGHT, SIGHT_ANGLE))


func _physics_process(delta: float) -> void:
	if state == State.CALM or person.is_staggering():
		return
	if person.controller != self and not (_pending and person.take_control(self, PRIORITY)):
		_stop_everything() # something else has him
		return
	_pending = false
	var player := threat(get_tree())
	if player == null:
		_finish()
		return
	_timer -= delta
	_shout_left -= delta
	_unseen = 0.0 if _sees(player) else _unseen + delta
	match state:
		State.SHOCKED:
			if _timer <= 0.0 and not person.is_changing_seat():
				_react(choose())
		State.FETCH: _fetch()
		State.LINE_UP: _line_up(player, delta)
		State.AIM: _aim(player)
		State.CLOSE_IN: _close_in(player, delta)
		State.STRIKE: _strike(delta)
		State.RECOVER:
			if _timer <= 0.0:
				_go_on()
		State.KEEP_AWAY: _keep_away(player)
		State.HIDE:
			if not person.is_walking and not person.is_changing_seat() or _timer <= 0.0:
				person.act(CharacterLook.Action.IDLE)
				_face(player.global_position)
				person.pose(StaffFightClips.COWER, randf_range(0.8, 1.3))
				_enter(State.COWER, randf_range(5.0, 11.0))
		State.COWER:
			if _timer <= 0.0:
				_wind_down()
		State.FREEZE:
			if _timer <= 0.0:
				_wind_down()


func _react(chosen: Reaction) -> void:
	reaction = chosen
	person.end_pose()
	match chosen:
		Reaction.FLEE:
			_flee()
		Reaction.THROW:
			_turns_left = randi_range(1, 3)
			_start_throw()
		Reaction.HIT:
			_turns_left = randi_range(2, 4)
			_start_attack()
		Reaction.FREEZE:
			person.pose(StaffFightClips.FREEZE, randf_range(0.8, 1.4))
			_enter(State.FREEZE, randf_range(2.0, 4.5))
			if randf() < 0.5:
				_shout("FIGHT_FREEZE")
		Reaction.HIDE:
			_run_to(_hiding_place())
			_enter(State.HIDE, 6.0)


## To security. The Witness can already do that.
func _flee() -> void:
	var player := threat(get_tree())
	var witness := Watcher.of(person) as Witness
	_stop_everything()
	_let_go()
	# With his own fight over, his state is what the witness makes him feel.
	if witness == null or person.state == Person.State.ALARMED or not witness.run_from(player):
		if person.take_control(self, PRIORITY):
			_enter(State.KEEP_AWAY, randf_range(3.0, 6.0))


# --- Throwing ---

func _start_throw() -> void:
	if not claim(person, THROWERS):
		give_way()
		return
	_enter(State.FETCH, 0.45)
	_patience = 6.0
	if item != null:
		return
	item = _lying_item()
	if item != null:
		_run_to(item.global_position)
		_timer = 3.0
	else:
		person.act(CharacterLook.Action.IDLE)
		person.pose(StaffFightClips.GRAB, randf_range(0.9, 1.2))


## Pick up, or grab what is here.
func _fetch() -> void:
	if not is_instance_valid(item):
		item = null
	if item != null and item.holder == null:
		if item.global_position.distance_to(person.global_position) > 0.9 and person.is_walking and _timer > 0.0:
			return
		if item.global_position.distance_to(person.global_position) > 1.4:
			item = null
			give_way()
			return
		item.hold_by(person)
		person.act(CharacterLook.Action.IDLE)
		person.pose(StaffFightClips.GRAB)
		_timer = 0.4
	if _timer > 0.0:
		return
	_take_something()
	_enter(State.LINE_UP if person.is_in_group(THROWERS) else State.CLOSE_IN, 0.0)


func _take_something() -> void:
	if item == null:
		item = ThrownItem.make(person.get_parent(), ThrownItem.kind_near(get_tree(), person.global_position),
				StaffFightClips.grip_of(person.look).global_position)
		item.hold_by(person)


func _lying_item() -> ThrownItem:
	for thing: ThrownItem in get_tree().get_nodes_in_group(ThrownItem.GROUP):
		if thing.holder == null and not thing.is_flying \
				and thing.global_position.distance_to(person.global_position) < PICK_UP_RANGE \
				and absf(thing.global_position.y - person.global_position.y) < 0.4:
			return thing
	return null


## Looks for a place from which he can hit him.
func _line_up(player: Node3D, delta: float) -> void:
	_patience -= delta
	var distance := _distance(player)
	if _patience <= 0.0 or _unseen > 3.0:
		_wind_down()
	elif distance < THROW_NEAR - 1.2 and claim(person, CLOSE):
		# Too close to throw: then hit with what he is holding.
		person.remove_from_group(THROWERS)
		reaction = Reaction.HIT
		_patience = 5.0
		_enter(State.CLOSE_IN)
	elif distance < THROW_NEAR:
		_run_to(_away_from(player, THROW_NEAR + 1.5))
		if person.nearest_walkable(_goal).distance_to(person.global_position) < 0.5:
			_wind_down() # stuck
	elif distance > THROW_FAR or _unseen > 0.0:
		_run_to(player.global_position)
	else:
		person.act(CharacterLook.Action.IDLE)
		_face(player.global_position)
		var time := randf_range(0.5, 0.8)
		var clip := StaffFightClips.LOB if item != null and item.is_big() else StaffFightClips.THROW
		person.pose(clip, StaffFightClips.HIT_TIME / time)
		_enter(State.AIM, time)


func _aim(player: Node3D) -> void:
	_face(player.global_position)
	if _timer > 0.0:
		return
	_turns_left -= 1
	if is_instance_valid(item):
		item.throw_at(player.global_position + Vector3.UP * CHEST, person)
		if randf() < 0.3:
			_shout("FIGHT_THROW")
	item = null
	_enter(State.RECOVER, randf_range(0.5, 1.1))


# --- Hitting ---

func _start_attack() -> void:
	if not claim(person, CLOSE):
		give_way()
		return
	_patience = 7.0
	if item == null and randf() < 0.55:
		person.act(CharacterLook.Action.IDLE)
		person.pose(StaffFightClips.GRAB)
		_enter(State.FETCH, 0.4)
	else:
		_enter(State.CLOSE_IN)


func _close_in(player: Node3D, delta: float) -> void:
	_patience -= delta
	if _patience <= 0.0 or _unseen > 3.0:
		_wind_down()
	elif _distance(player) > REACH or _unseen > 0.0:
		_run_to(player.global_position)
	else:
		_swing = Swing.new()
		_swing.wind_up = randf_range(0.4, 0.6)
		_swing.clip = StaffFightClips.SMASH if item != null else StaffFightClips.PUNCH
		_swing.start(person, player)
		_enter(State.STRIKE)


func _strike(delta: float) -> void:
	var outcome := _swing.update(delta)
	if outcome == Swing.Outcome.PENDING:
		return
	_turns_left -= 1
	_patience = 5.0
	_enter(State.RECOVER, randf_range(0.6, 1.0) + (0.6 if outcome == Swing.Outcome.BLOCKED else 0.0))


## After a throw or blow: again, or has it been enough?
func _go_on() -> void:
	person.end_pose()
	if _turns_left <= 0:
		_wind_down()
	elif person.is_in_group(THROWERS):
		_start_throw()
	else:
		_enter(State.CLOSE_IN)


# --- Keeping distance ---

func _keep_away(player: Node3D) -> void:
	if _timer <= 0.0:
		_wind_down()
	elif _distance(player) < (SAFE_FROM_AIM if _is_threatened() else SAFE):
		if not person.is_walking:
			var place := _away_from(player, SAFE_FROM_AIM + 2.0 if _is_threatened() else SAFE + 2.0)
			if place.distance_to(person.global_position) > 0.6:
				_run_to(place)
			elif _is_threatened():
				_corner(player) # nowhere left to go
			else:
				_face(player.global_position)
	elif not person.is_walking:
		_face(player.global_position)
		if _shout_left <= 0.0:
			_shout("FIGHT_SHOUT")


## Is the player still aiming or hitting within his reach?
func _is_threatened() -> bool:
	var watcher := Watcher.of(person)
	return watcher != null and watcher.sees_threat()


## Cornered: fight back if there is room for it, otherwise duck away.
func _corner(player: Node3D) -> void:
	if get_tree().get_nodes_in_group(CLOSE).size() < MAX_CLOSE and randf() < 0.6:
		_react(Reaction.HIT)
		return
	person.act(CharacterLook.Action.IDLE)
	_face(player.global_position)
	person.pose(StaffFightClips.COWER, randf_range(0.8, 1.3))
	_enter(State.COWER, randf_range(4.0, 8.0))


## A point away from the player, as straight as possible and walkable.
func _away_from(player: Node3D, distance: float) -> Vector3:
	var out := person.global_position - player.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.FORWARD
	var best := person.global_position
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var point := person.nearest_walkable(player.global_position + out.rotated(Vector3.UP, turn) * distance)
		if point.distance_to(player.global_position) > best.distance_to(player.global_position) + 0.3:
			best = point
	return best


## Behind the nearest desk, with the desk between him and the player.
func _hiding_place() -> Vector3:
	var player := threat(get_tree())
	var best := Vector3.INF
	for desk: Node3D in get_tree().get_nodes_in_group("workstations"):
		var away := desk.global_position - player.global_position
		away.y = 0.0
		if away.length() < 2.5 or desk.global_position.distance_to(person.global_position) > 9.0:
			continue
		var point := person.nearest_walkable(desk.global_position + away.normalized() * 1.3)
		if point.distance_to(person.global_position) < best.distance_to(person.global_position):
			best = point
	return best if best.is_finite() else _away_from(player, 7.0)


# --- Wrapping up ---

## The fight is over. If security does not know anything yet, he goes to fetch them.
func _wind_down() -> void:
	if _is_threatened() and threat(get_tree()) != null:
		_stay_alert()
		return
	_end_action()
	if _should_warn() and randf() < 0.7:
		_flee()
	elif state != State.KEEP_AWAY and randf() < 0.6:
		_enter(State.KEEP_AWAY, randf_range(3.0, 7.0))
	else:
		_finish()


## As long as the player is a threat, nobody calms down: he chooses again what he does.
func _stay_alert() -> void:
	var was := state
	_end_action()
	if was != State.KEEP_AWAY:
		_enter(State.KEEP_AWAY, randf_range(2.0, 4.0))
		return
	var next := choose()
	_react(next if next != Reaction.FREEZE else Reaction.HIDE)


func _finish() -> void:
	_stop_everything()
	_let_go()


func _let_go() -> void:
	if person.controller != self:
		return
	person.stop()
	person.act(CharacterLook.Action.IDLE)
	person.walk_speed = _normal_speed
	person.release_control(self)


func _enter(new_state: State, seconds: float = 0.0) -> void:
	state = new_state
	_timer = seconds
	_unseen = 0.0


## Drops what he has and gives up his place.
func _end_action() -> void:
	unclaim(person)
	_swing = null
	if is_instance_valid(item) and item.holder == person:
		item.let_go()
	item = null
	if person.controller == self:
		person.stop()
		person.end_pose()


func _stop_everything() -> void:
	_end_action()
	_pending = false
	if state != State.CALM:
		person.walk_speed = _normal_speed
	state = State.CALM


# --- Helpers ---

func _sees(player: Node3D) -> bool:
	var watcher := Watcher.of(person)
	return watcher == null or watcher.can_see(player, 14.0, 360.0)


func _distance(body: Node3D) -> float:
	return Watcher._flat(body.global_position - person.global_position).length()


func _face(at: Vector3) -> void:
	var offset := at - person.global_position
	person.face(atan2(-offset.x, -offset.z))


func _run_to(point: Vector3) -> void:
	person.walk_speed = RUN_SPEED
	if person.is_changing_seat() or person.is_walking and _goal.distance_to(point) < 0.3:
		return
	_goal = point
	person.walk_to(point)


func _shout(line: String) -> void:
	_shout_left = SHOUT_TIME + randf() * 2.0
	Speech.say(person, Texts.pick(line), 1.8)
