class_name Crowd
extends Gathering
## Crowd. An accident makes a racket: whoever is nearby and free hurries there,
## looks for a while and leaves again. At most one at a time. Put one in the level.

signal started(place: Vector3)

const HEARING := 20.0
## Nobody comes to look at this.
const SILENT: Array[StringName] = [&"pencil"]
const INNER_RADIUS := 1.5
## When the circle is full, they stand in rows behind it.
const OUTER_RADIUS := 5.0
## They stay this long from when the first one is there.
const STAY_SECONDS := 18.0
## And never longer than this after the strike.
const MAX_SECONDS := 36.0

var _age: float = 0.0
var _since_first: float = 0.0


func _ready() -> void:
	speed = 3.0
	lines = Texts.all("CROWD_LINE")
	Events.accident_struck.connect(_on_accident_struck)


func _physics_process(delta: float) -> void:
	if is_active():
		_age += delta
		if arrived_count() > 0 or _since_first > 0.0:
			_since_first += delta
		if _since_first >= STAY_SECONDS or _age >= MAX_SECONDS:
			dismiss()
	super(delta)


func _on_accident_struck(accident: Accident, victims: Array[Node3D]) -> void:
	if is_active() or accident.cause in SILENT \
			or not victims.any(func(victim: Node3D) -> bool: return victim is Person):
		return
	var center := accident.global_position
	var people := _who_comes(center)
	var places := places_around(get_tree(), center, people.size(), INNER_RADIUS, OUTER_RADIUS)
	for i in mini(people.size(), places.size()):
		call_person(people[i], places[i], center)
	_age = 0.0
	_since_first = 0.0
	if is_active():
		started.emit(center)


## Whoever hears it, and whoever is in the room with him then: if one goes to look,
## they all go. The nearest first, he stands in front.
func _who_comes(center: Vector3) -> Array[Person]:
	var able: Array[Person] = []
	var rooms: Array[OfficeRoom] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.is_helpless() or person.is_hidden or not _may_take(person):
			continue
		able.append(person)
		var room := OfficeRoom.at(get_tree(), person.global_position)
		if room != null and _flat(person.global_position - center) <= HEARING:
			rooms.append(room)
	able = able.filter(func(person: Person) -> bool:
		return _flat(person.global_position - center) <= HEARING \
				or rooms.has(OfficeRoom.at(get_tree(), person.global_position)))
	able.sort_custom(func(a: Person, b: Person) -> bool:
		return _flat(a.global_position - center) < _flat(b.global_position - center))
	return able


## A treat is not interrupted.
func _may_take(person: Person) -> bool:
	var routine := Routine.of(person)
	return routine == null or routine.activity != Routine.TREAT
