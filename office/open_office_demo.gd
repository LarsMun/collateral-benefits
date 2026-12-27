extends Node3D
## Proefversie van de kantoortuin, om de look te beoordelen. Een deel van het
## personeel werkt, de rest loopt rond. Nog zonder spelregels.

const PERSON := preload("res://people/person.tscn")
const SEATED := [0, 1, 3, 4, 6, 8, 9]
const WALKERS := 4

## Plek (x, z), kijkrichting in graden, en wat hij daar doet.
const STOPS := [
	[Vector2(10.0, 3.2), -90.0, CharacterLook.Action.DRINK],
	[Vector2(9.7, 1.2), -90.0, CharacterLook.Action.INTERACT],
	[Vector2(-9.2, -0.4), 90.0, CharacterLook.Action.TALK],
	[Vector2(-2.4, -3.3), 0.0, CharacterLook.Action.IDLE],
	[Vector2(5.5, -3.3), 0.0, CharacterLook.Action.DRINK],
	[Vector2(-9.8, 2.6), 90.0, CharacterLook.Action.INTERACT],
	[Vector2(1.6, 3.2), 180.0, CharacterLook.Action.TALK],
	[Vector2(-6.5, -3.3), 0.0, CharacterLook.Action.IDLE],
]

var _taken: Dictionary[int, bool] = {}


func _ready() -> void:
	# Alvast klaarzetten, anders hapert het beeld bij de eerste beweging.
	OfficeClips.library(&"men")
	OfficeClips.library(&"women")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, SEATED.size() + WALKERS)
	var desks := $OpenOffice/Furniture.get_children().filter(
			func(node: Node) -> bool: return node is Workstation)
	for index: int in SEATED:
		var desk: Workstation = desks[index]
		var person := _add_person(looks.pop_back())
		person.sit_at(desk.occupy(), CharacterLook.Action.TYPE)
	for i in WALKERS:
		var person := _add_person(looks.pop_back())
		person.walk_speed = randf_range(1.35, 1.7)
		person.position = Vector3(-6.0 + i * 4.0, 0.0, 3.0)
		_wander(person)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene.call_deferred()


func _add_person(appearance: Appearance) -> Person:
	var person: Person = PERSON.instantiate()
	person.appearance = appearance
	add_child(person)
	return person


func _wander(person: Person) -> void:
	await get_tree().create_timer(randf_range(0.8, 3.0)).timeout
	var stop := -1
	while is_inside_tree() and not person.health.is_dead:
		_taken.erase(stop)
		var free := range(STOPS.size()).filter(func(i: int) -> bool: return not _taken.has(i) and i != stop)
		stop = free.pick_random()
		_taken[stop] = true
		var spot: Vector2 = STOPS[stop][0]
		person.walk_to(Vector3(spot.x, 0.0, spot.y))
		await person.arrived
		person.face(deg_to_rad(STOPS[stop][1]))
		person.act(STOPS[stop][2])
		await get_tree().create_timer(randf_range(3.0, 7.0)).timeout
