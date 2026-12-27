class_name Guard
extends CharacterBody3D
## Bewaker: patrouilleert, schrikt op als hij de speler ziet, valt aan en
## zoekt op de laatst bekende plek als hij hem kwijt is.

enum State { PATROL, ALERT, ATTACK, SEARCH, HELD }

@export_group("Patrouille")
## Node met Marker3D's als kinderen, in loopvolgorde. Leeg: hij blijft op zijn post.
@export var route: Node3D
@export var wait_at_point: float = 1.0
@export var patrol_speed: float = 2.0

@export_group("Zicht")
@export var sight_range: float = 12.0
@export_range(10.0, 360.0, 5.0) var sight_angle: float = 110.0
## Tijd tussen zien en schieten.
@export var reaction_time: float = 0.5
@export_flags_3d_physics var sight_blockers: int = 1 # world

@export_group("Gevecht")
@export var chase_speed: float = 4.0
@export var preferred_distance: float = 6.0
@export var turn_speed_degrees: float = 360.0
## Zo lang blijft hij doorvechten nadat hij je uit het oog verliest.
@export var memory_time: float = 0.4
@export var search_time: float = 3.0

const EYE_HEIGHT := 1.0
const ACCELERATION := 30.0
const MAX_TRAVEL_TIME := 12.0
## Na zoveel seconden laten bewakers een verdachte collega weer met rust.
const GRUDGE_TIME := 15.0

var state := State.PATROL
## Op wie hij het gemunt heeft: de speler, of een collega na een hack.
var target: CharacterBody3D
## Snelheid waarmee iets hem meeneemt, zoals een lopende band.
var carried: Vector3

var _timer: float = 0.0 # tijd in de huidige toestand of wachtfase
var _travel_time: float = 0.0
var _unseen_time: float = 0.0
var _last_seen: Vector3
var _point_index: int = 0
var _grudge: float = 0.0
var _screamed: bool = false
var _post: Transform3D

@onready var health: Health = $Health
@onready var gun: Gun = $Gun
@onready var agent: NavigationAgent3D = $Agent
@onready var state_label: Label3D = $StateLabel
@onready var mark_label: Label3D = $MarkLabel
@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var alarm: Alarm = get_tree().get_first_node_in_group("alarm")


func _ready() -> void:
	_post = global_transform
	target = player
	health.damaged.connect(_on_damaged.unbind(1))
	health.died.connect(_on_died)
	if alarm:
		alarm.sighted.connect(_on_alarm_sighted)
	_enter(State.PATROL)


func _physics_process(delta: float) -> void:
	if state == State.HELD:
		return
	_check_target(delta)
	var sees := _can_see_target()
	# Van een verdachte collega geeft de centrale de positie door.
	if sees or _is_hunting():
		_last_seen = target.global_position

	var move := Vector3.ZERO
	match state:
		State.PATROL:
			move = _patrol(sees, delta)
		State.ALERT:
			move = _alert(delta)
		State.ATTACK:
			move = _attack(sees, delta)
		State.SEARCH:
			move = _search(sees, delta)
	_apply_movement(move, delta)


func _enter(new_state: State) -> void:
	var was := state
	state = new_state
	_timer = 0.0
	_travel_time = 0.0
	_unseen_time = 0.0
	match state:
		State.PATROL:
			state_label.text = ""
		State.ALERT, State.SEARCH:
			state_label.text = "?"
			if was == State.PATROL:
				Sfx.play(self, &"question", global_position)
		State.ATTACK:
			state_label.text = "!"
			Sfx.play(self, &"exclaim", global_position, -4.0)


# --- Toestanden: geven elk de gewenste snelheid terug ---

func _patrol(sees: bool, delta: float) -> Vector3:
	if sees:
		_enter(State.ALERT)
		return Vector3.ZERO

	var points := route.get_child_count() if route else 0
	var goal := _post.origin
	if points > 0:
		goal = (route.get_child(_point_index % points) as Node3D).global_position

	if not _arrived(goal, delta):
		return _walk_to(goal, patrol_speed, delta)

	_timer += delta
	var wait := wait_at_point
	if points == 0:
		_turn_to(-_post.basis.z, delta)
	elif route.get_child(_point_index % points) is RoutePoint:
		var point: RoutePoint = route.get_child(_point_index % points)
		wait = point.wait_time
		if point.look:
			_turn_to(-point.global_basis.z, delta)
	if points > 0 and _timer >= wait:
		_point_index = (_point_index + 1) % points
		_timer = 0.0
		_travel_time = 0.0
	return Vector3.ZERO


func _alert(delta: float) -> Vector3:
	_turn_to(_last_seen - global_position, delta)
	_timer += delta
	if _timer >= reaction_time:
		_enter(State.ATTACK)
	return Vector3.ZERO


func _attack(sees: bool, delta: float) -> Vector3:
	_unseen_time = 0.0 if sees else _unseen_time + delta
	if sees and alarm and target == player:
		alarm.report(_last_seen)
	if _unseen_time > memory_time:
		_enter(State.SEARCH)
		return Vector3.ZERO

	var to_player := _last_seen - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	var move := Vector3.ZERO
	if distance > preferred_distance + 1.0:
		move = _direction_to(_last_seen) * chase_speed
	elif distance < preferred_distance - 2.0:
		move = -to_player.normalized() * patrol_speed

	# Lopen en kijken staan los van elkaar: hij blijft altijd op je gericht.
	_turn_to(to_player, delta)
	if sees and (-global_basis.z).angle_to(to_player) < deg_to_rad(8.0):
		gun.try_fire(self)
	return move


func _search(sees: bool, delta: float) -> Vector3:
	if sees:
		_enter(State.ALERT)
		return Vector3.ZERO
	if not _arrived(_last_seen, delta):
		return _walk_to(_last_seen, chase_speed, delta)

	# Ter plekke: kijk om je heen, daarna terug naar de route.
	# Zolang het alarm loopt blijft hij zoeken.
	_timer += delta
	rotation.y += cos(_timer * 2.5) * 2.5 * delta
	if _timer >= search_time and not (alarm and alarm.active):
		_enter(State.PATROL)
	return Vector3.ZERO


# --- Zicht ---

func _can_see_target() -> bool:
	if not _is_alive(target):
		return false
	var to_player := target.global_position - global_position
	to_player.y = 0.0

	# Tijdens een gevecht let hij beter op: rondom en verder.
	var hunting := _is_hunting()
	var fighting := hunting or state == State.ATTACK or state == State.ALERT
	if to_player.length() > (30.0 if hunting else sight_range * (1.5 if fighting else 1.0)):
		return false
	if not fighting and (-global_basis.z).angle_to(to_player) > deg_to_rad(sight_angle / 2.0):
		return false

	var eye := Vector3.UP * EYE_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(
			global_position + eye, target.global_position + eye, sight_blockers)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- Bewegen ---

## Waar als het doel bereikt is, als hij niet dichterbij kan komen, of als hij
## er te lang over doet.
func _arrived(goal: Vector3, delta: float) -> bool:
	var offset := goal - global_position
	offset.y = 0.0
	if offset.length() < 0.7 or _travel_time > MAX_TRAVEL_TIME:
		return true
	if agent.target_position.is_equal_approx(goal) and agent.is_navigation_finished():
		return true
	_travel_time += delta
	return false


func _walk_to(goal: Vector3, speed: float, delta: float) -> Vector3:
	var direction := _direction_to(goal)
	_turn_to(direction, delta)
	return direction * speed


## Richting van de volgende stap op het pad, om obstakels heen.
func _direction_to(goal: Vector3) -> Vector3:
	if not agent.target_position.is_equal_approx(goal):
		agent.target_position = goal
	var next := agent.get_next_path_position()
	if agent.is_navigation_finished():
		return Vector3.ZERO
	var direction := next - global_position
	direction.y = 0.0
	return direction.normalized()


func _turn_to(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() < 0.01:
		return
	var angle := atan2(-direction.x, -direction.z)
	rotation.y = rotate_toward(rotation.y, angle, deg_to_rad(turn_speed_degrees) * delta)


func _apply_movement(move: Vector3, delta: float) -> void:
	if not is_on_floor():
		move = Vector3(velocity.x, 0.0, velocity.z) # in de lucht valt er niets te sturen
		if global_position.y < -0.6 and not _screamed:
			_screamed = true
			Sfx.play(self, &"scream", global_position)
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(move, ACCELERATION * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	velocity += carried
	move_and_slide()
	velocity.x = flat.x
	velocity.z = flat.z
	carried = Vector3.ZERO


# --- Geluid ---

## Gaat kijken waar een geluid vandaan kwam, tenzij hij al iets beters te doen heeft.
func hear_noise(at: Vector3, radius: float) -> void:
	if _is_hunting() or (state != State.PATROL and state != State.SEARCH):
		return
	if global_position.distance_to(at) > radius:
		return
	# Op vloerhoogte zoeken, anders kiest hij soms de bovenkant van een krat.
	var on_floor := Vector3(at.x, global_position.y, at.z)
	_last_seen = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), on_floor)
	_enter(State.SEARCH)


# --- Collega's tegen elkaar ---

## Wordt aangewezen als indringer: alle andere bewakers keren zich tegen hem.
func mark_as_intruder() -> void:
	mark_label.visible = true
	get_tree().call_group("guards", "turn_on", self)


func turn_on(other: Guard) -> void:
	if other == self or state == State.HELD or _is_hunting():
		return
	target = other
	_grudge = GRUDGE_TIME
	_last_seen = other.global_position
	_enter(State.SEARCH)


func _is_hunting() -> bool:
	return is_instance_valid(target) and target != player


func _check_target(delta: float) -> void:
	if target == player:
		return
	_grudge -= delta
	if _is_alive(target) and _grudge > 0.0:
		return
	if is_instance_valid(target):
		target.mark_label.visible = false
	target = player
	mark_label.visible = get_tree().get_nodes_in_group("guards").any(
			func(other: Guard) -> bool: return other.target == self)
	_enter(State.PATROL)


## Zonder type, want de ander kan al opgeruimd zijn.
func _is_alive(body: Variant) -> bool:
	return is_instance_valid(body) and not Health.of(body).is_dead


# --- Opgepakt worden ---

func grab() -> void:
	velocity = Vector3.ZERO
	target = player
	_enter(State.HELD)
	state_label.text = "?!"


func release() -> void:
	rotation = Vector3(0.0, rotation.y, 0.0)
	velocity = Vector3.ZERO
	_last_seen = global_position
	_enter(State.SEARCH)


# --- Alarm ---

func _on_alarm_sighted(at: Vector3) -> void:
	if _is_hunting() or (state != State.PATROL and state != State.SEARCH):
		return
	# Iedere bewaker krijgt een eigen plek in de buurt, zodat ze niet
	# allemaal op hetzelfde punt staan te dringen.
	var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 2.0)
	_last_seen = NavigationServer3D.map_get_closest_point(
			agent.get_navigation_map(), at + offset)
	_enter(State.SEARCH)


# --- Schade ---

func _on_damaged() -> void:
	if state == State.HELD or _is_hunting():
		return
	# Beschoten door een collega? Dan schiet hij terug.
	for other: Guard in get_tree().get_nodes_in_group("guards"):
		if other != self and other.target == self:
			turn_on(other)
			return
	# Geraakt zonder je te zien: hij gaat kijken waar het vandaan kwam.
	if state == State.PATROL or state == State.SEARCH:
		if is_instance_valid(player):
			_last_seen = player.global_position
		_enter(State.SEARCH)


func _on_died() -> void:
	var level := get_tree().current_scene
	var crushed := health.last_cause == Press.CAUSE
	var shredded := health.last_cause == Shredder.CAUSE
	if not shredded:
		Gore.pool(level, global_position, 1.3 if crushed else 0.8)
	if not crushed and not shredded: # die machines regelen hun eigen resten en geluid
		Sfx.play(self, &"squish", global_position)
		Gore.chunks(level, global_position + Vector3.UP, 12)
	queue_free()
