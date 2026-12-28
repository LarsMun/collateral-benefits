class_name BloodInquiry
extends RefCounted
## Iemand heeft bloed gevonden: schrikken, om zich heen kijken en soms het spoor
## volgen. Daarna beslist zijn Watcher wat hij ermee doet.

enum Step { SHOCK, LOOK, FOLLOW }

const HOP := 3.5
const MOST := 6
const FOLLOW_CHANCE := 0.55
const LOOK_TIME := 1.4

## Van het gevonden bloed naar het eind van het spoor.
var points: Array[Vector3] = []
var follows: bool = randf() < FOLLOW_CHANCE

var _person: Person
var _step := Step.SHOCK
var _timer: float = randf_range(0.8, 1.2)
var _look_from: float
var _patience: float = 25.0


## Verzamelt het spoor en merkt het als gevonden, zodat niet iedereen het meldt.
static func find(tree: SceneTree, person: Person, first: Stain) -> BloodInquiry:
	var trail := BloodInquiry.new()
	trail._person = person
	var last := first
	while last != null and trail.points.size() < MOST:
		last.set_meta(&"found", true)
		trail.points.append(last.global_position)
		var next: Stain = null
		for other: Stain in tree.get_nodes_in_group("stains"):
			if other.is_suspicious and not other.has_meta(&"found") \
					and other.global_position.distance_to(last.global_position) < HOP \
					and (next == null or other.global_position.distance_to(last.global_position) \
					< next.global_position.distance_to(last.global_position)):
				next = other
		last = next
	return trail


func last_point() -> Vector3:
	return points[-1]


## Waar als hij klaar is met kijken.
func update(delta: float) -> bool:
	_timer -= delta
	match _step:
		Step.SHOCK:
			if _timer <= 0.0:
				_step = Step.LOOK
				_timer = LOOK_TIME
				_look_from = _person.rotation.y
				_person.act(CharacterLook.Action.IDLE)
		Step.LOOK:
			_person.face(_look_from + sin(_timer * TAU / LOOK_TIME) * 1.2)
			if _timer <= 0.0:
				if not follows or points.size() < 2:
					return true
				_step = Step.FOLLOW
				points.remove_at(0)
				_person.walk_to(_person.nearest_walkable(points[0]))
		Step.FOLLOW:
			_patience -= delta
			if _person.is_walking or _person.is_changing_seat() or _person.look.is_busy():
				return _patience <= 0.0
			if points.size() == 1:
				return true
			points.remove_at(0)
			_person.walk_to(_person.nearest_walkable(points[0]))
	return false
