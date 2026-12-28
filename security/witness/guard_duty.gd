class_name GuardDuty
extends Watcher
## Een bewaker met dienst. Na een melding gaat hij naar de plek waar de speler
## gezien is, achtervolgt hem en geeft het op als hij hem lang genoeg kwijt is.

enum State { OFF, GO_LOOK, CHASE, LOOK_AROUND, CAUGHT }

## Iets langzamer dan de consultant die snelwandelt (3,0).
const CHASE_SPEED := 2.65
## Na zoveel seconden achtervolgen is hij buiten adem. Zo kun je hem kwijtraken,
## want anders blijft hij je om elke hoek net zien.
const BREATH_TIME := 6.0
const TIRED_SPEED := 1.65
const SEARCH_SPEED := 1.8
const CATCH_DISTANCE := 1.1
const HUNT_RANGE := 10.0
const HUNT_ANGLE := 170.0
## Zo dichtbij merkt hij je ook achter zijn rug.
const NEAR_RANGE := 2.0
## Zo lang weet hij nog waar je heen ging nadat je uit beeld bent.
const MEMORY_TIME := 0.5
const GIVE_UP_TIME := 25.0
## Buiten adem heeft hij er sneller genoeg van.
const TIRED_GIVE_UP_TIME := 4.0
const LOOK_TIME := 2.0
const SEARCH_RADIUS := 5.0

const GIVE_UP_LINES: Array[String] = ["Loos alarm. Ik schrijf het op.",
		"Niemand gezien. Zaak gesloten.", "Mijn pauze begon tien minuten geleden."]

const MURDER_LINE := "Dit is niet volgens de Arbo."

var state := State.OFF

var _last_seen: Vector3
var _unseen: float = 0.0
var _timer: float = 0.0
var _goal: Vector3
var _chased: float = 0.0
var _look_from: float = 0.0


static func any_active(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("guard_duties").any(
			func(duty: GuardDuty) -> bool: return duty.is_active())


func _ready() -> void:
	super()
	add_to_group("guard_duties")
	Events.alarm_raised.connect(_on_alarm_raised)
	Events.player_caught.connect(_on_player_caught)


func is_active() -> bool:
	return state != State.OFF and not person.health.is_dead


func _is_busy() -> bool:
	return state != State.OFF


func _is_alert() -> bool:
	return state == State.CHASE or state == State.CAUGHT


## Hij ziet het zelf: meteen erachteraan, zonder schrik.
func _on_noticed(player: Node3D) -> bool:
	if not _start(player.global_position):
		return false
	_spot_player()
	Events.alarm_raised.emit(person)
	return true


## Hij vindt het lichaam zelf: zoeken in de buurt. Waar de speler is, weet hij niet.
func _on_murder_found(body: Person) -> bool:
	if not _start(body.global_position):
		return false
	body.set_meta(&"reported", true)
	Speech.say(person, MURDER_LINE)
	Events.alarm_raised.emit(person)
	return true


func _on_alarm_raised(reporter: Person) -> void:
	var player := _player()
	if reporter == person or person.health.is_dead or player == null \
			or state == State.CHASE or state == State.CAUGHT:
		return
	var source := Watcher.of(reporter) if reporter else null
	_start(source.seen_at if source else player.global_position)


func _start(at: Vector3) -> bool:
	if not person.take_control(self, FRIGHT_PRIORITY):
		return false
	_shock_left = 0.0
	suspicion = 0.0
	_last_seen = at
	_unseen = 0.0
	_chased = 0.0
	state = State.GO_LOOK
	_go(at, CHASE_SPEED)
	return true


func _act(delta: float) -> void:
	if state == State.CAUGHT:
		return
	var player := _player()
	if player == null:
		_give_up()
		return
	_unseen += delta
	if can_see(player, HUNT_RANGE, HUNT_ANGLE) or can_see(player, NEAR_RANGE, 360.0):
		_unseen = 0.0
		if state != State.CHASE:
			_spot_player()
	if _unseen >= (GIVE_UP_TIME if _chased < BREATH_TIME else TIRED_GIVE_UP_TIME):
		_give_up()
		return

	match state:
		State.CHASE:
			_chased += delta
			_chase(player)
		State.GO_LOOK:
			if not person.is_walking:
				state = State.LOOK_AROUND
				_timer = 0.0
				_look_from = person.rotation.y
		State.LOOK_AROUND:
			_timer += delta
			person.face(_look_from + sin(_timer * 3.0) * 1.3) # links en rechts kijken
			if _timer >= LOOK_TIME:
				state = State.GO_LOOK
				_go(_search_point(), SEARCH_SPEED)


func _spot_player() -> void:
	state = State.CHASE
	Sfx.play(self, &"exclaim", global_position, -4.0)


func _chase(player: Node3D) -> void:
	if _unseen > MEMORY_TIME:
		state = State.GO_LOOK
		_go(_last_seen, CHASE_SPEED if _chased < BREATH_TIME else TIRED_SPEED)
		return
	_last_seen = player.global_position
	if _unseen == 0.0 and _distance_to(player) <= CATCH_DISTANCE:
		_catch(player)
	elif not person.is_walking or _goal.distance_to(_last_seen) > 0.3:
		_go(_last_seen, CHASE_SPEED if _chased < BREATH_TIME else TIRED_SPEED)


func _catch(player: Node3D) -> void:
	if _is_out_of_reach():
		return
	state = State.CAUGHT
	person.act(CharacterLook.Action.TALK)
	_face(player.global_position)
	Speech.say(person, "Mag ik uw pasje even zien?", 4.0)
	Events.player_caught.emit(person)


func _go(point: Vector3, speed: float) -> void:
	_goal = point
	_run_to(point, speed)


## Een plek in de buurt van waar hij de speler het laatst zag.
func _search_point() -> Vector3:
	var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var point := _last_seen + offset * randf_range(2.0, SEARCH_RADIUS)
	var map := person.agent.get_navigation_map()
	if NavigationServer3D.map_get_regions(map).is_empty():
		return point
	return NavigationServer3D.map_get_closest_point(map, point)


func _give_up() -> void:
	Speech.say(person, GIVE_UP_LINES.pick_random())
	_let_go()
	_abort()


## Pas als de laatste bewaker stopt, is het alarm voorbij.
func _abort() -> void:
	var was := state
	state = State.OFF
	if was != State.OFF and was != State.CAUGHT and not any_active(get_tree()):
		Events.alarm_cleared.emit()


## Een collega heeft hem: de rest mag weer aan het werk.
func _on_player_caught(guard: Person) -> void:
	if guard != person and is_active():
		state = State.OFF
		_let_go()


## Na een geslaagde opdracht pakt hij de speler niet meer.
func _is_out_of_reach() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Consultant
	return player != null and player.is_untouchable
