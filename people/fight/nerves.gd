class_name Nerves
extends Node
## Hoe gespannen de verdieping is, van 0 tot 3 (groep "nerves"). Stijgt met elk
## gevonden slachtoffer en spoor en zakt heel langzaam. Eén per level.
## 1: men kijkt vaker om. 2: men zoekt elkaar op en verdenkt sneller.
## 3: paniek, sommigen willen naar huis en de bewaker blijft lopen.

signal level_changed(level: int)

const MOST := 3.0
## Van een niveau naar het vorige in ruim twee minuten.
const CALMING := 0.0065
## Meer dan dit wordt het niet van gewone ongevallen.
const ACCIDENT_LIMIT := 1.0
## Tijd tot volle verdenking, per niveau.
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


## Een niveau blijft tot de waarde er duidelijk onder zakt.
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


## Een deel van het kantoor wil weg. De lift komt niet.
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


## Wie er bij de lift staan of erheen onderweg zijn.
func leavers() -> Array[Person]:
	return _leavers.guests()
