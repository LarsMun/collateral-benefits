class_name Gathering
extends Node
## Laat mensen naar een punt komen, daar mopperend blijven staan en weer gaan.
## Wie tussendoor door iets belangrijkers wordt bestuurd, haakt vanzelf weer aan
## als hij vrijkomt. Zie Crowd (samenloop) en FireAlarm.

## De laatste is weer vertrokken.
signal dispersed

const NEAR := 0.6
const STUCK_SECONDS := 2.5
const TRIES := 3
const RETRY_SECONDS := 0.3
## Niet allemaal in dezelfde tel weer weg.
const LEAVE_SPREAD := 2.5
## Alleen wie erbij staat, hoort ze praten.
const EARSHOT := 11.0
const TALK_SECONDS := 2.4
const SPACING := 0.72
## Zo ver van een deuropening gaat niemand staan.
const DOOR_CLEARANCE := 1.2

class Guest:
	var place: Vector3
	var focus: Vector3
	var is_held: bool = false
	var has_arrived: bool = false
	var normal_speed: float
	var still: float = 0.0
	var last_position: Vector3
	var tries: int = 0
	var wait: float = 0.0
	var talk_left: float = 0.0
	var on_control: Callable


## Tussen dagritme (0) en ongeval (10).
var priority: int = 6
var speed: float = 2.3
var lines: Array[String] = []

var _guests: Dictionary[Person, Guest] = {}
var _is_leaving: bool = false
var _line_left: float = 1.5
var _last_line: int = -1


func is_active() -> bool:
	return not _guests.is_empty()


func guests() -> Array[Person]:
	return _guests.keys()


## Hoeveel er op hun plek staan.
func arrived_count() -> int:
	return _guests.values().filter(func(guest: Guest) -> bool:
		return guest.is_held and guest.has_arrived).size()


## Vraagt iemand om te komen en naar `focus` te kijken.
func call_person(person: Person, place: Vector3, focus: Vector3) -> void:
	if _guests.has(person):
		return
	_is_leaving = false
	var guest := Guest.new()
	guest.place = place
	guest.focus = focus
	guest.on_control = _on_control_changed.bind(person)
	person.control_changed.connect(guest.on_control)
	_guests[person] = guest


## Het is voorbij. Iedereen pakt zijn dagritme weer op.
func dismiss() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	for person in _guests:
		_guests[person].wait = randf_range(0.0, LEAVE_SPREAD)


func _physics_process(delta: float) -> void:
	if _guests.is_empty():
		return
	for person: Variant in _guests.keys():
		if not is_instance_valid(person) or person.health.is_dead:
			_forget(person)
			continue
		var guest := _guests[person]
		guest.wait -= delta
		if _is_leaving:
			if guest.wait <= 0.0 or not guest.is_held:
				_forget(person)
		elif guest.is_held:
			_guide(person, guest, delta)
		elif guest.wait <= 0.0:
			guest.wait = RETRY_SECONDS
			_hold(person, guest)
	if not _is_leaving:
		_grumble(delta)
	if _guests.is_empty():
		_is_leaving = false
		dispersed.emit()


## In te vullen: mag hij nu weg bij wat hij doet? Voorrang wordt al bekeken.
func _may_take(_person: Person) -> bool:
	return true


func _hold(person: Person, guest: Guest) -> void:
	if not _may_take(person) or not person.take_control(self, priority):
		return
	guest.is_held = true
	guest.has_arrived = false
	guest.normal_speed = person.walk_speed
	guest.still = 0.0
	person.walk_speed = speed * randf_range(0.93, 1.07)
	person.walk_to(guest.place)


func _guide(person: Person, guest: Guest, delta: float) -> void:
	if person.is_changing_seat() or person.look.is_busy():
		return
	if guest.has_arrived:
		if guest.talk_left > 0.0:
			guest.talk_left -= delta
			if guest.talk_left <= 0.0:
				person.act(CharacterLook.Action.IDLE)
		if _flat(person.global_position - guest.place) > 1.2: # uitgegleden of weggeduwd
			guest.has_arrived = false
		return
	if not person.is_walking:
		if _flat(person.global_position - guest.place) < NEAR:
			_arrive(person, guest)
			return
		person.walk_to(guest.place)
	guest.still += delta
	if person.global_position.distance_to(guest.last_position) > 0.3:
		guest.last_position = person.global_position
		guest.still = 0.0
	elif guest.still > STUCK_SECONDS:
		_help_along(person, guest)


## Hij staat klem: eerst losschuiven, en anders is hier ook goed.
func _help_along(person: Person, guest: Guest) -> void:
	guest.still = 0.0
	guest.tries += 1
	if guest.tries >= TRIES:
		guest.place = person.global_position
		_arrive(person, guest)
		return
	person.shift_to(person.nearest_walkable(person.global_position))
	person.walk_to(guest.place)


func _arrive(person: Person, guest: Guest) -> void:
	guest.has_arrived = true
	person.act(CharacterLook.Action.IDLE)
	var offset := guest.focus - person.global_position
	person.face(atan2(-offset.x, -offset.z) + randf_range(-0.15, 0.15))


func _grumble(delta: float) -> void:
	_line_left -= delta
	if _line_left > 0.0 or lines.is_empty():
		return
	var present: Array[Person] = _guests.keys().filter(func(person: Person) -> bool:
		return _guests[person].is_held and _guests[person].has_arrived)
	if present.is_empty():
		return
	_line_left = randf_range(2.8, 4.2)
	var speaker: Person = present.pick_random()
	speaker.act(CharacterLook.Action.TALK)
	_guests[speaker].talk_left = TALK_SECONDS
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and _flat(player.global_position - speaker.global_position) < EARSHOT \
			and OfficeRoom.at(get_tree(), player.global_position) == OfficeRoom.at(get_tree(), speaker.global_position):
		_last_line = (_last_line + randi_range(1, lines.size() - 1)) % lines.size()
		Speech.say(speaker, lines[_last_line], TALK_SECONDS)


## Laat iemand los, als hij nog van ons is.
func _forget(person: Variant) -> void:
	var guest: Guest = _guests[person]
	if is_instance_valid(person):
		if guest.is_held and not person.health.is_dead:
			person.stop()
			person.act(CharacterLook.Action.IDLE)
			person.release_control(self) # geeft via _on_control_changed zijn tempo terug
		person.control_changed.disconnect(guest.on_control)
	_guests.erase(person)


func _on_control_changed(holder: Object, person: Person) -> void:
	var guest := _guests[person]
	if holder != self and guest.is_held:
		guest.is_held = false
		guest.has_arrived = false
		guest.wait = RETRY_SECONDS
		person.walk_speed = guest.normal_speed


# --- Plekken ---

## Vrije plekken rond een punt, de dichtstbijzijnde kring eerst. Blijft in
## dezelfde ruimte en aan dezelfde kant van de muur.
static func places_around(tree: SceneTree, center: Vector3, count: int,
		from_radius: float = 0.0, to_radius: float = 7.0) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var map := tree.root.find_world_3d().navigation_map
	var has_paths := not NavigationServer3D.map_get_regions(map).is_empty()
	# Een raam zit in de muur; de vloer ervoor hoort bij de ruimte.
	var anchor := NavigationServer3D.map_get_closest_point(map, center) if has_paths else center
	var room := OfficeRoom.at(tree, anchor)
	var radius := from_radius
	while radius <= to_radius and result.size() < count:
		var steps := maxi(1, int(TAU * radius / 0.4))
		for i in steps:
			var point := center + Vector3.BACK.rotated(Vector3.UP, i * TAU / steps) * radius
			if result.size() >= count:
				break
			if OfficeRoom.at(tree, point) != room \
					or result.any(func(other: Vector3) -> bool: return _flat(other - point) < SPACING) \
					or _has_body(tree, point):
				continue
			if has_paths and (not _is_near_by_foot(map, anchor, point, radius) or _is_in_doorway(tree, map, point, room)):
				continue
			result.append(point)
		radius += 0.5
	return result


static func _is_near_by_foot(map: RID, from: Vector3, point: Vector3, radius: float) -> bool:
	if _flat(NavigationServer3D.map_get_closest_point(map, point) - point) > 0.12:
		return false
	var path := NavigationServer3D.map_get_path(map, from, point, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	return not path.is_empty() and _flat(path[-1] - point) < 0.3 and length < radius * 1.6 + 1.5


## Kun je hiervandaan zo een andere ruimte in lopen? Dan sta je in de weg.
static func _is_in_doorway(tree: SceneTree, map: RID, point: Vector3, room: OfficeRoom) -> bool:
	for i in 16:
		var beyond := point + Vector3.BACK.rotated(Vector3.UP, i * TAU / 16.0) * DOOR_CLEARANCE
		if OfficeRoom.at(tree, beyond) != room and _is_near_by_foot(map, point, beyond, 0.0):
			return true
	return false


static func _has_body(tree: SceneTree, point: Vector3) -> bool:
	return tree.get_nodes_in_group("people").any(func(node: Node) -> bool:
		return node is Person and node.is_helpless() and _flat(node.global_position - point) < 0.8)


static func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()
