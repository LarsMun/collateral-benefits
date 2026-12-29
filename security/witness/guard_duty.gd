class_name GuardDuty
extends Watcher
## A guard on duty. After a report he goes to the place where the player
## was seen, chases him and lays into him with his baton. He gives
## up when he has lost the player for long enough. If he does not know who did it, he
## only searches: the player is then an ordinary passer-by.
##
## He alternates ordinary blows with a heavy one, which is lethal at once. You see that
## coming; step aside and he is briefly off balance. Then every blow lands double.

enum State { OFF, GO_LOOK, CHASE, LOOK_AROUND, STRIKE, RECOVER }

## Slightly slower than the consultant walking briskly (3.0).
const CHASE_SPEED := 2.65
## After this many seconds of chasing he is out of breath. That is how you can lose him,
## because otherwise he keeps just spotting you around every corner.
const BREATH_TIME := 6.0
const TIRED_SPEED := 1.65
const SEARCH_SPEED := 1.8
const ATTACK_DISTANCE := 1.2
## If there is no room left next to the player, he stays here.
const WAIT_DISTANCE := 2.7
## Good for about four stabs.
const HEALTH := 200.0
const POISE := 0.55
const WIND_UP := 0.45
const HEAVY_WIND_UP := 0.8
const HEAVY_DAMAGE := 100.0
const OFF_BALANCE_TIME := 1.0
const HUNT_RANGE := 10.0
const HUNT_ANGLE := 170.0
## This close he notices you behind his back too.
const NEAR_RANGE := 2.0
## This long he still knows where you went after you are out of sight.
const MEMORY_TIME := 0.5
const GIVE_UP_TIME := 25.0
## Out of breath he has had enough sooner.
const TIRED_GIVE_UP_TIME := 4.0
const LOOK_TIME := 2.0
## This long he searches if nobody knows who it was.
const SEARCH_TIME := 14.0
const SEARCH_RADIUS := 5.0


## His own step; the Person's state follows: on duty he is fighting.
var state := State.OFF:
	set(value):
		state = value
		if is_instance_valid(person):
			person.feel(self, Person.State.CALM if value == State.OFF else Person.State.FIGHTING)

var _last_seen: Vector3
var _unseen: float = 0.0
var _timer: float = 0.0
var _goal: Vector3
var _chased: float = 0.0
var _look_from: float = 0.0
var _swing: Swing
## Who attacked him while he still knew nothing.
var _attacker: Node3D
## He already asked the player whether he saw anything.
var _has_asked: bool = false
## This many ordinary blows left, then a heavy one.
var _until_heavy: int = randi_range(1, 3)
var _baton := MeshInstance3D.new()


static func any_active(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("guard_duties").any(
			func(duty: GuardDuty) -> bool: return duty.is_active())


func _ready() -> void:
	super()
	add_to_group("guard_duties")
	PeopleEvents.alarm_raised.connect(_on_alarm_raised)
	person.health.max_health = HEALTH
	person.health.current = HEALTH
	person.poise = POISE
	_baton.mesh = _baton_mesh()
	_baton.visible = false
	StaffFightClips.grip_of(person.look).add_child(_baton)


func is_active() -> bool:
	return state != State.OFF and not person.health.is_dead


func _is_busy() -> bool:
	return state != State.OFF


func _is_alert() -> bool:
	return state in [State.CHASE, State.STRIKE, State.RECOVER]


## Is he about to deal a heavy blow?
func is_winding_up_heavy() -> bool:
	return state == State.STRIKE and _swing != null and _swing.is_heavy


## The player hit him, or a colleague he was with.
func fight_back(player: Node3D) -> void:
	if state == State.OFF:
		_attacker = player
		remember_player()
		_answer_attack()
	elif state == State.GO_LOOK or state == State.LOOK_AROUND:
		_recognise(player)
	if person.is_staggering() and state in [State.STRIKE, State.RECOVER]:
		_end_swing() # thrown off his stride
		state = State.CHASE


## If he is still staggering, it comes as soon as he is standing again.
func _answer_attack() -> void:
	if person.is_staggering():
		return
	if is_instance_valid(_attacker) and state == State.OFF and not person.is_helpless():
		seen_at = _attacker.global_position
		_on_noticed(_attacker)
	_attacker = null


func _physics_process(delta: float) -> void:
	if _attacker != null:
		_answer_attack()
	super(delta)


## Reinforcements: straight to where the player was last.
func send_to(point: Vector3, knows: bool = true) -> void:
	_start(point, knows)


## He now sees for himself who is doing it, and passes it on to the rest.
func _recognise(player: Node3D) -> void:
	knows_culprit = true
	_last_seen = player.global_position
	_unseen = 0.0
	_spot_player()
	get_tree().call_group("guard_duties", "_be_told", _last_seen)


func _be_told(at: Vector3) -> void:
	if is_active() and not knows_culprit:
		knows_culprit = true
		_start(at, true)


## He sees it himself: straight after him, without being startled.
func _on_noticed(player: Node3D) -> bool:
	seen_at = player.global_position
	if not _start(player.global_position, true):
		return false
	_spot_player()
	PeopleEvents.alarm_raised.emit(person)
	return true


## He finds the body himself: search nearby. He does not know where the player is.
func _on_murder_found(body: Person) -> bool:
	if not _start(body.global_position, false):
		return false
	body.set_meta(&"reported", true)
	Speech.say(person, Texts.one("GUARD_MURDER"))
	PeopleEvents.alarm_raised.emit(person)
	return true


func _on_blood_found() -> void:
	if _start(seen_at, false):
		Speech.say(person, Texts.one("GUARD_BLOOD"))
		PeopleEvents.alarm_raised.emit(person)


func _on_alarm_raised(reporter: Person) -> void:
	var player := _player()
	if reporter == person or person.health.is_dead or player == null or _is_alert():
		return
	var source := Watcher.of(reporter) if reporter else null
	_start(source.seen_at if source else player.global_position, source == null or source.knows_culprit)


func _start(at: Vector3, knows: bool) -> bool:
	if not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_shock_left = 0.0
	suspicion = 0.0
	knows_culprit = knows or (knows_culprit and is_active())
	_has_asked = false
	_last_seen = at
	_unseen = 0.0
	_chased = 0.0
	state = State.GO_LOOK
	_go(at, CHASE_SPEED)
	return true


func _act(delta: float) -> void:
	_baton.visible = true
	var player := Fighter.threat(get_tree())
	if player == null:
		_give_up()
		return
	_unseen += delta
	if not knows_culprit:
		_look_at_passer_by(player)
	elif can_see(player, HUNT_RANGE, HUNT_ANGLE) or can_see(player, NEAR_RANGE, 360.0):
		_unseen = 0.0
		if not _is_alert():
			_spot_player()
	if _unseen >= (SEARCH_TIME if not knows_culprit else GIVE_UP_TIME if _chased < BREATH_TIME else TIRED_GIVE_UP_TIME):
		_give_up()
		return

	match state:
		State.CHASE:
			_chased += delta
			_chase(player)
		State.STRIKE:
			_strike(delta)
		State.RECOVER:
			_chased = maxf(_chased - delta, 0.0) # catch his breath for a moment
			_timer -= delta
			if _timer <= 0.0:
				_end_swing()
				state = State.CHASE
		State.GO_LOOK:
			if not person.is_walking:
				state = State.LOOK_AROUND
				_timer = 0.0
				_look_from = person.rotation.y
		State.LOOK_AROUND:
			_timer += delta
			person.face(_look_from + sin(_timer * 3.0) * 1.3) # look left and right
			if _timer >= LOOK_TIME:
				state = State.GO_LOOK
				_go(_search_point(), SEARCH_SPEED)


## As long as he does not know who it was, the player only stands out when he does something.
func _look_at_passer_by(player: Node3D) -> void:
	if is_instance_valid(_saboteur) and _sees_sabotage(_saboteur):
		_recognise(player)
	elif not _has_asked and _distance_to(player) < 4.0 and can_see(player):
		_has_asked = true
		Speech.say(person, Texts.pick("GUARD_ASK"), 2.5)


## He sees a blow while searching too.
func _on_sabotage_performed(sabotage: Sabotage, actor: Node3D) -> void:
	if is_active() and not knows_culprit and actor != null and actor.is_in_group("player") \
			and not person.is_helpless() and _sees_sabotage(actor):
		_saboteur = null
		_recognise(actor)
		return
	super(sabotage, actor)


func _spot_player() -> void:
	remember_player()
	state = State.CHASE
	Sfx.play(self, &"exclaim", global_position, -4.0)


func _chase(player: Node3D) -> void:
	if _unseen > MEMORY_TIME:
		Fighter.unclaim(person)
		state = State.GO_LOOK
		_go(_last_seen, CHASE_SPEED if _chased < BREATH_TIME else TIRED_SPEED)
		return
	_last_seen = player.global_position
	var distance := _distance_to(player)
	if distance > WAIT_DISTANCE + 1.0:
		Fighter.unclaim(person)
	if _unseen == 0.0 and distance <= WAIT_DISTANCE and not Fighter.claim(person, Fighter.CLOSE, true):
		if person.is_walking:
			person.act(CharacterLook.Action.IDLE)
		_face(player.global_position)
	elif _unseen == 0.0 and distance <= ATTACK_DISTANCE:
		_attack(player)
	elif not person.is_walking or _goal.distance_to(_last_seen) > 0.3:
		_go(_last_seen, CHASE_SPEED if _chased < BREATH_TIME else TIRED_SPEED)


func _attack(_player_near: Node3D) -> void:
	_swing = Swing.new()
	_swing.kind = &"baton"
	if _until_heavy <= 0:
		_until_heavy = randi_range(1, 3)
		_swing.is_heavy = true
		_swing.damage = HEAVY_DAMAGE
		_swing.force = 5.5
		_swing.wind_up = HEAVY_WIND_UP * randf_range(0.95, 1.12)
		_swing.tracking = 0.5
		_swing.width = 0.5
		_swing.reach = 1.75
		_swing.clip = StaffFightClips.BATON_HEAVY
		Sfx.play(self, &"rise", global_position, -2.0, 1.5)
		if randf() < 0.5:
			Speech.say(person, Texts.pick("GUARD_HEAVY"), 1.0)
	else:
		_until_heavy -= 1
		_swing.wind_up = WIND_UP * randf_range(0.9, 1.15)
		_swing.reach = 1.6
		_swing.clip = [StaffFightClips.BATON, StaffFightClips.BATON_BACK, StaffFightClips.SMASH].pick_random()
	_swing.start(person, _player_near)
	state = State.STRIKE


func _strike(delta: float) -> void:
	mark.warn(_swing.is_heavy)
	var outcome := _swing.update(delta)
	if outcome == Swing.Outcome.PENDING:
		return
	mark.warn(false)
	state = State.RECOVER
	_timer = randf_range(0.45, 0.85)
	if _swing.is_heavy:
		get_tree().call_group("camera_rig", "shake", 0.1)
		if outcome != Swing.Outcome.LANDED:
			_timer = OFF_BALANCE_TIME * randf_range(0.95, 1.2)
			person.is_off_balance = true
			person.pose(StaffFightClips.OFF_BALANCE)
	elif outcome == Swing.Outcome.BLOCKED:
		_timer += 0.3


func _end_swing() -> void:
	_swing = null
	mark.warn(false)
	person.is_off_balance = false
	if person.controller == self:
		person.end_pose()


func _go(point: Vector3, speed: float) -> void:
	_goal = point
	_run_to(point, speed)


## A place near where he last saw the player.
func _search_point() -> Vector3:
	var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var point := _last_seen + offset * randf_range(2.0, SEARCH_RADIUS)
	var map := person.agent.get_navigation_map()
	if NavigationServer3D.map_get_regions(map).is_empty():
		return point
	return NavigationServer3D.map_get_closest_point(map, point)


func _give_up() -> void:
	Speech.say(person, Texts.pick("GUARD_GIVE_UP" if _player() != null else "GUARD_DONE"))
	_let_go()
	_abort()


## Only when the last guard stops is the alarm over.
func _abort() -> void:
	var was := state
	state = State.OFF
	knows_culprit = false
	_end_swing()
	_baton.visible = false
	Fighter.unclaim(person)
	if was != State.OFF and not any_active(get_tree()):
		PeopleEvents.alarm_cleared.emit()


## A baton with a side handle, along the thumb.
static func _baton_mesh() -> Mesh:
	var builder := FurnitureBuilder.new()
	builder.cylinder("plastic_dark", 0.019, 0.58, Vector3(0, 0, 0.12), 0.006, 10, Vector3(-90, 0, 0))
	builder.cylinder("brass", 0.022, 0.03, Vector3(0, 0, -0.06), 0.004, 10, Vector3(-90, 0, 0))
	builder.cylinder("plastic_dark", 0.015, 0.1, Vector3(0, 0, -0.07), 0.004, 8, Vector3(0, 0, -90))
	return builder.build()
