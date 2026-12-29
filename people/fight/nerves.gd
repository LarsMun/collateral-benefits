class_name Nerves
extends Node
## How tense the floor is, from 0 to 3 (group "nerves"). Rises with every
## victim and trace found and drops very slowly. One per level.
## 1: people look round more often. 2: people seek each other out and suspect sooner.
## 3: panic, some want to go home and the guard keeps patrolling.

signal level_changed(level: int)

const MOST := 3.0
## From one level to the previous in just over two minutes.
const CALMING := 0.0065
## Ordinary accidents do not raise it higher than this.
const ACCIDENT_LIMIT := 1.0
## Time to full suspicion, per level.
const NOTICE_FACTORS: Array[float] = [1.0, 0.9, 0.7, 0.55]
const LEAVE_CHANCE := 0.35

var value: float = 0.0

var _level: int = 0
var _leavers := Gathering.new()


static func in_tree(tree: SceneTree) -> Nerves:
	return tree.get_first_node_in_group("nerves") as Nerves


static func level_of(tree: SceneTree) -> int:
	var nerves := in_tree(tree)
	return nerves.level() if nerves != null else 0


static func raise(tree: SceneTree, amount: float, limit: float = MOST) -> void:
	var nerves := in_tree(tree)
	if nerves != null and nerves.value < limit:
		nerves.value = minf(nerves.value + amount, limit)


func _ready() -> void:
	add_to_group("nerves")
	_leavers.priority = 5
	_leavers.speed = 2.4
	_leavers.lines = Texts.all("NERVES_LIFT")
	add_child(_leavers)


## A level stays until the value drops clearly below it.
func level() -> int:
	return _level


func _physics_process(delta: float) -> void:
	value = maxf(value - CALMING * delta, 0.0)
	var now := _level
	while now < 3 and value >= now + 0.95:
		now += 1
	while now > 0 and value < now - 0.7:
		now -= 1
	if now == _level:
		return
	var rises := now > _level
	_level = now
	level_changed.emit(now)
	if rises:
		get_tree().call_group("office_hud", "announce", Texts.pick("NERVES_%d" % now))
	if now == 3:
		_send_home()
	elif _leavers.is_active():
		_leavers.dismiss()


## Part of the office wants to leave. The lift does not come.
func _send_home() -> void:
	var lifts := Spot.of_kind(get_tree(), Spot.Kind.LIFT)
	if lifts.is_empty():
		return
	var people: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.is_helpless() or person.profile == null or person.profile.job != StaffProfile.Job.EMPLOYEE:
			continue
		if person.profile.personality == StaffProfile.Personality.PANICKER or randf() < LEAVE_CHANCE:
			people.append(person)
	var lift := lifts[0].global_position
	var places := Gathering.places_around(get_tree(), lift, people.size(), 0.6, 5.0)
	for i in mini(people.size(), places.size()):
		_leavers.call_person(people[i], places[i], lift + Vector3.FORWARD * 2.0)


## Who are standing at the lift or on their way there.
func leavers() -> Array[Person]:
	return _leavers.guests()
