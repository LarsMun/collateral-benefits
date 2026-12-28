class_name Notebook
extends Node
## Houdt bij wie de speler heeft gezien of aangesproken, en wat hij van ze vindt.
## Alleen het uiterlijk: de rest moet hij zelf uitzoeken.

signal changed

enum Mark { NONE, SUSPECT, CLEARED }

const SIGHT := 6.0
const LOOK_TIME := 0.25


class Entry:
	var profile: StaffProfile
	var appearance: Appearance
	var mark: Mark = Mark.NONE
	var was_spoken: bool = false
	## Code van de ruimte waar hij het laatst gezien is, of leeg op de gang.
	var last_room: String = ""


var entries: Array[Entry] = []

var _look_left: float = 0.0

@onready var _player: Consultant = get_parent()


func _physics_process(delta: float) -> void:
	_look_left -= delta
	if _look_left > 0.0 or not _player.is_active():
		return
	_look_left = LOOK_TIME
	for node in get_tree().get_nodes_in_group("staff"):
		var person := node as Person
		if person != null and not person.health.is_dead and not person.is_hidden and _can_see(person):
			note(person)


## Schrijft iemand op, of werkt zijn regel bij.
func note(person: Person, was_spoken: bool = false) -> void:
	if person.profile == null:
		return
	var room := OfficeRoom.at(get_tree(), person.global_position)
	var place := room.display_name if room != null else ""
	var entry := entry_of(person.profile)
	if entry == null:
		entry = Entry.new()
		entry.profile = person.profile
		entry.appearance = person.appearance
		entries.append(entry)
	elif entry.last_room == place and (entry.was_spoken or not was_spoken):
		return
	entry.last_room = place
	entry.was_spoken = entry.was_spoken or was_spoken
	changed.emit()


func entry_of(profile: StaffProfile) -> Entry:
	for entry in entries:
		if entry.profile == profile:
			return entry
	return null


## Nog een keer hetzelfde teken haalt het weg.
func toggle_mark(entry: Entry, mark: Mark) -> void:
	entry.mark = Mark.NONE if entry.mark == mark else mark
	changed.emit()


func _can_see(person: Person) -> bool:
	return Reach.flat_distance(_player.global_position, person.global_position) <= SIGHT \
			and not Reach.is_blocked(_player, person.global_position)
