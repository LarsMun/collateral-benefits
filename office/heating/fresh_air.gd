class_name FreshAir
extends Node
## One employee who is too hot: puffing behind his desk, walking to the loose
## window, cooling off there and going back. If something more important takes him over, or
## he dies, this is over by itself. If the window is loose,
## WindowAccident does the rest.

signal finished

enum Stage { PUFFING, WALKING, AIRING, DONE }

## Above the routine and calling out, below the crowd and the fire alarm.
const PRIORITY := 5
const PUFF_TIME := Vector2(7.0, 12.0)
const AIR_TIME := Vector2(9.0, 13.0)
const SPEED := 2.0
const NEAR := 0.5
const STUCK_SECONDS := 2.5
const TRIES := 3

var person: Person
var stage := Stage.PUFFING

var _heating: Heating
var _spot: Spot
var _left: float
var _line_left: float
var _speed: float
var _still: float = 0.0
var _last_position: Vector3
var _tries: int = 0
var _fan: Fanning


## Only whoever is just busy with his routine notices the temperature.
static func can_start(who: Person) -> bool:
	return not who.is_helpless() and not who.is_hidden and not who.is_slipping() and not who.is_changing_seat() \
			and (who.controller == null or who.controller is Routine)


static func start(heating: Heating, who: Person) -> FreshAir:
	var trip := FreshAir.new()
	if not who.take_control(trip, PRIORITY):
		trip.free()
		return null
	trip.person = who
	trip._heating = heating
	heating.add_child(trip)
	return trip


func _ready() -> void:
	_left = randf_range(PUFF_TIME.x, PUFF_TIME.y)
	_line_left = randf_range(1.0, 2.0)
	_speed = person.walk_speed
	person.act(CharacterLook.Action.SIT)
	_fan = Fanning.attach_to(person.look)
	person.control_changed.connect(_on_control_changed)
	person.health.died.connect(finish)
	person.tree_exiting.connect(finish)


func _exit_tree() -> void:
	finish()


func is_at_desk() -> bool:
	return stage == Stage.PUFFING


func is_finished() -> bool:
	return stage == Stage.DONE


## Done, or broken off. Lets go of everything that was still his.
func finish() -> void:
	if is_finished():
		return
	stage = Stage.DONE
	if is_instance_valid(_fan):
		_fan.stop()
	if is_instance_valid(_spot):
		_spot.release(person)
	if is_instance_valid(person):
		person.control_changed.disconnect(_on_control_changed)
		person.health.died.disconnect(finish)
		person.tree_exiting.disconnect(finish)
		person.walk_speed = _speed
		if person.controller == self:
			person.stop()
			person.release_control(self)
	finished.emit()
	queue_free()


func _physics_process(delta: float) -> void:
	match stage:
		Stage.PUFFING:
			_puff(delta)
		Stage.WALKING:
			_walk(delta)
		Stage.AIRING:
			_left -= delta
			if _left <= 0.0:
				finish()


func _puff(delta: float) -> void:
	if not person.is_seated: # someone pushed him out of his chair
		finish()
		return
	_line_left -= delta
	if _line_left <= 0.0:
		_line_left = randf_range(4.5, 7.0)
		Speech.say(person, Texts.pick("HOT_LINE"))
	# He has set his mind on the window: whoever was not walking there yet does
	# not go any more. If someone is already standing there, he keeps puffing until that person is gone.
	if _spot == null:
		var spot := _heating.fresh_air_spot()
		if spot != null and spot.claim(person):
			_spot = spot
	_left -= delta
	if _left > 0.0 or _spot == null:
		return
	stage = Stage.WALKING
	_fan.stop()
	person.walk_speed = SPEED * randf_range(0.93, 1.07)
	person.walk_to(_spot.global_position)
	Speech.say(person, Texts.pick("AIR_LINE"))


func _walk(delta: float) -> void:
	if person.is_changing_seat() or person.look.is_busy() or person.is_slipping():
		return
	if not person.is_walking:
		if Reach.flat_distance(person.global_position, _spot.global_position) < NEAR:
			_arrive()
			return
		person.walk_to(_spot.global_position)
	_still += delta
	if person.global_position.distance_to(_last_position) > 0.3:
		_last_position = person.global_position
		_still = 0.0
	elif _still > STUCK_SECONDS:
		_still = 0.0
		_tries += 1
		if _tries >= TRIES:
			finish()
			return
		person.shift_to(person.nearest_walkable(person.global_position))


func _arrive() -> void:
	stage = Stage.AIRING
	_left = randf_range(AIR_TIME.x, AIR_TIME.y)
	person.act(CharacterLook.Action.IDLE)
	person.face(_spot.global_rotation.y)
	_heating.report_aired(person)


func _on_control_changed(holder: Object) -> void:
	if holder != self:
		finish()
