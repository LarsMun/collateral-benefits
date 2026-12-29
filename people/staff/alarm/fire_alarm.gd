class_name FireAlarm
extends Node3D
## The fire alarm: call points on the wall, siren, amber lights. All the staff
## walks to the assembly point by the lifts, waits there and goes back to
## work. Put one in the level. Group: "fire_alarm".

signal started
signal stopped

enum State { READY, RINGING, OUT_OF_ORDER }

const CALL_POINT := preload("res://people/staff/alarm/call_point.tscn")
const RING_SECONDS := 45.0
const OUT_OF_ORDER_SECONDS := 90.0
## Higher than a crowd: people move away from a fire, not from a colleague.
const PRIORITY := 7
## Running, for everyone: faster than SudsPuddle.RUN_PACE, even with the spread.
const WALK_SPEED := 2.7
const BLINK_SECONDS := 0.9
const LOUD_SECONDS := 9.0
## Spots against a corridor wall, with the front facing into the corridor.
const PLACES: Array[Transform3D] = [
	Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(-12.0, 0.98, -1.55)),
	Transform3D(Basis.IDENTITY, Vector3(7.7, 0.98, -5.75)),
]

var state := State.READY

var _age: float = 0.0
var _siren: AudioStreamPlayer
var _lamps: Array[OmniLight3D] = []
var _glass: Array[MeshInstance3D] = []
var _gathering := Gathering.new()


func _ready() -> void:
	add_to_group("fire_alarm")
	_gathering.name = "Gathering"
	_gathering.priority = PRIORITY
	_gathering.speed = WALK_SPEED
	_gathering.lines = Texts.all("ALARM_LINE")
	add_child(_gathering)
	for place in PLACES:
		var point: Node3D = CALL_POINT.instantiate()
		point.transform = place
		add_child(point)
		_lamps.append(point.get_node("Lamp"))
		_glass.append(point.get_node("Beacon"))
		var sabotage: AlarmSabotage = point.get_node("Sabotage")
		sabotage.alarm = self
		sabotage.performed.connect(ring)
	_lamps.append(_ceiling_lamp(assembly_point()))
	for lamp in _lamps:
		lamp.visible = false


## Where everyone gathers: in the corridor, in front of the lifts.
func assembly_point() -> Vector3:
	var lifts := Spot.of_kind(get_tree(), Spot.Kind.LIFT)
	return lifts[0].global_position if not lifts.is_empty() else global_position


func gathering() -> Gathering:
	return _gathering


func ring() -> void:
	if state != State.READY:
		return
	state = State.RINGING
	_age = 0.0
	_siren = Sfx.loop(self, &"alarm", -14.0)
	_call_everyone()
	get_tree().call_group("office_hud", "announce", Texts.one("ALARM_ANNOUNCEMENT"))
	started.emit()


func _physics_process(delta: float) -> void:
	if state == State.READY:
		return
	_age += delta
	if state == State.RINGING:
		_blink()
		_siren.volume_db = -14.0 if _age < LOUD_SECONDS else -24.0
		if _age >= RING_SECONDS:
			_stop()
	elif _age >= RING_SECONDS + OUT_OF_ORDER_SECONDS:
		state = State.READY


func _stop() -> void:
	state = State.OUT_OF_ORDER
	_siren.queue_free()
	for lamp in _lamps:
		lamp.visible = false
	for beacon in _glass:
		beacon.transparency = 0.0
	_gathering.dismiss()
	stopped.emit()


## The nearest gets the spot closest to the lift. Whoever is unconscious
## joins when he comes round.
func _call_everyone() -> void:
	var center := assembly_point()
	var people: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if not person.health.is_dead:
			people.append(person)
	people.sort_custom(func(a: Person, b: Person) -> bool:
		return a.global_position.distance_to(center) < b.global_position.distance_to(center))
	var places := Gathering.places_around(get_tree(), center, people.size(), 0.5)
	for i in mini(people.size(), places.size()):
		# Half look at the lift, the rest at each other.
		var focus := center + (Vector3.FORWARD * 3.0 if i % 2 == 0 else Vector3.ZERO)
		_gathering.call_person(people[i], places[i], focus)


func _blink() -> void:
	var is_lit := fmod(_age, BLINK_SECONDS) < BLINK_SECONDS * 0.5
	for lamp in _lamps:
		lamp.visible = is_lit
	for beacon in _glass:
		beacon.transparency = 0.0 if is_lit else 0.6


func _ceiling_lamp(at: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.62, 0.15)
	lamp.light_energy = 1.6
	lamp.omni_range = 6.5
	add_child(lamp)
	lamp.global_position = at + Vector3.UP * 2.6
	return lamp
