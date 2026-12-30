class_name Routine
extends Node
## Daily routine of a Person (the parent of this node). He works at his fixed place
## and makes outings in between. Every need rises evenly and the highest
## wins, so whoever follows him recognises the pattern after a few minutes.

## He starts on something else. Empty: someone else controls him.
signal activity_changed(activity: StringName)

enum State { IDLE, WALKING, BUSY, CHATTING }

const WORK := &"work"
const CHAT := &"chat"
const PATROL := &"patrol"
const CLEAN := &"clean"
const GUARD_POST := &"guard_post"
const FLEE := &"flee"
## Invited to the cake, see TreatBreak.
const TREAT := &"treat"

## Where someone with that personality keeps returning to.
const FAVOURITES: Dictionary[StaffProfile.Personality, StringName] = {
	StaffProfile.Personality.COFFEE: &"coffee",
	StaffProfile.Personality.SMOKER: &"smoke",
	StaffProfile.Personality.TALKER: CHAT,
}
## Here stands someone whose workplace is unusable.
const WITHOUT_DESK: Array[StringName] = [&"window", &"meeting", &"coffee"]
const FAVOURITE_RATE := 2.5
const COMPANY_RATE := 2.0
const WORK_SECONDS := 13.0
const POST_SECONDS := 18.0
const CLEAN_SECONDS := 6.0
const PATROL_SECONDS := 2.5
const CHAT_SECONDS := 8.0
const PATROL_STOPS := 4

const WORKSTATION_DISTANCE := 1.2
const CHAT_DISTANCE := 1.25
const FRIGHT_DISTANCE := 9.0
const FRIGHT_PRIORITY := 20
const FLEE_SPEED := 3.6
## He keeps working this long if his favourite outing is taken.
const PATIENCE := 15.0
## He may stand still this long while he should be walking.
const STUCK_SECONDS := 2.5

const SMOKE_PUFFS := preload("res://people/staff/cigarette_smoke.tscn")

## One place where he is going to do something.
class Stop:
	var activity: StringName
	var spot: Spot
	var point: Vector3
	var angle: float = NAN
	var action := CharacterLook.Action.IDLE
	var seconds: float = 0.0
	var seat: Workstation
	## Ordinary chair at a Spot (child "Seat"), as at meetings and lunch.
	var chair: Node3D
	var colleague: Routine
	## Fixed activity (or its replacement), not an outing.
	var is_base: bool = false

	func is_sitting() -> bool:
		return seat != null or chair != null


## Speeds up waiting and needs, for tests. Walking stays just as fast.
@export var time_scale: float = 1.0
## The calm day of someone with an NpcCard (see follow_card).
@export var day_plan: DayPlan = preload(DayPlan.DEFAULT_PATH)

## Rate at which every need rises. He only does what is in here.
var rates: Dictionary[StringName, float] = {}
var needs: Dictionary[StringName, float] = {}
var state := State.IDLE
var activity: StringName = &""

var _person: Person
var _base_speed: float
var _stop: Stop
## What is left of the current place or of the waiting.
var _left: float = 0.0
var _queue: Array[Stop] = []
## Fixed round past the rooms, for the cleaner and the guard.
var _route: Array[Stop] = []
var _route_index: int = 0
var _base_done: int = 0
var _failures: int = 0
var _waited: float = 0.0
var _partner: Routine
var _last_partner: Routine
var _seeks_company: bool = false
var _chat_left: float = 0.0
var _fidget_left: float = 0.0
var _glancing: bool = false
var _still_time: float = 0.0
var _last_position: Vector3
var _puffs: CPUParticles3D
## Follows his NpcCard: works at his desk until a need is due (needs[id] >= 1).
var _by_card: bool = false
## How long he has been at his fixed place since his last outing.
var _desk_time: float = 0.0
var _desk_check: float = 0.0
var _whims_spread: float = 0.0
var _tempo: float = 1.0
var _card_rng := RandomNumberGenerator.new()


static func of(person: Person) -> Routine:
	for child in person.get_children():
		if child is Routine:
			return child
	return null


func _ready() -> void:
	_person = get_parent()
	if not _person.is_node_ready():
		await _person.ready
	_base_speed = _person.walk_speed
	if rates.is_empty():
		plan([&"coffee", &"toilet", &"window"])
	_person.control_changed.connect(_on_control_changed)
	_person.health.died.connect(_on_died)
	Events.accident_struck.connect(_on_accident_struck)


## Sets which outings he makes; the first comes first. Whatever belongs to his
## personality is added by itself and rises faster.
func plan(errands: Array[StringName]) -> void:
	rates.clear()
	needs.clear()
	var favourite: StringName = FAVOURITES.get(personality(), &"")
	var all := errands.duplicate()
	if favourite != &"" and not all.has(favourite):
		all.push_front(favourite)
	for i in all.size():
		rates[all[i]] = FAVOURITE_RATE if all[i] == favourite else 1.0
		needs[all[i]] = 20.0 * float(all.size() - i) / all.size()


## Lets his NpcCard decide his day: he works at his desk until a need calls him
## away and then goes back. Only for someone with a card (personal or through his
## role) and a desk; false for anyone else, who keeps plan().
func follow_card() -> bool:
	var profile := _person.profile if _person != null else (get_parent() as Person).profile
	if profile == null or not profile.has_card() or profile.role.base != StaffRole.Base.DESK:
		return false
	_by_card = true
	_card_rng.seed = profile.card_seed
	_whims_spread = day_plan.spread(profile.card_number(NpcCard.WHIMS))
	_tempo = day_plan.tempo_factor(profile.card_number(NpcCard.TEMPO))
	rates.clear()
	needs.clear()
	for need in Need.all():
		var seconds := need.interval(profile.card_number(need.field))
		if is_inf(seconds):
			continue
		# A need is due at 1; it rises from 0 to 1 in `seconds`. He starts somewhere in between.
		rates[need.errand] = 1.0 / maxf(seconds, 0.01)
		needs[need.errand] = _card_rng.randf()
	return true


## Does his NpcCard decide his day?
func is_by_card() -> bool:
	return _by_card


func personality() -> StaffProfile.Personality:
	return _person.profile.personality if _person.profile != null else StaffProfile.Personality.NONE


func role() -> StaffRole:
	return _person.profile.role if _person.profile != null else StaffRole.new()


## Puts him to work at his fixed place at once, without walking there.
## `part` is the part of the working time he still has ahead of him.
func start_at_base(part: float = 1.0) -> void:
	var stop: Stop = null
	if role().base == StaffRole.Base.CLEANING:
		var spot := _free_spot(Spot.of_kind(get_tree(), Spot.Kind.CLEANING))
		if spot != null:
			stop = _spot_stop(CLEAN, spot, CLEAN_SECONDS, CharacterLook.Action.INTERACT)
			stop.is_base = true
	else:
		stop = _base_stop()
	if stop == null or not _person.take_control(self, 0):
		return
	if stop.spot != null and not stop.spot.claim(_person):
		return
	_stop = stop
	_left = stop.seconds * part
	_desk_time = (1.0 - part) * day_plan.min_desk_seconds
	if stop.seat != null:
		_person.sit_at(stop.seat.occupy(), stop.action)
	else:
		_person.global_position = stop.point
		if not is_nan(stop.angle):
			_person.global_rotation.y = stop.angle
		_person.reset_physics_interpolation()
	_set_activity(stop.activity)
	_settle()


## Is he standing or sitting somewhere quietly, so that a colleague can talk to him?
func can_chat() -> bool:
	return state == State.BUSY and _person.controller == self \
			and not _person.is_changing_seat() and activity not in [&"toilet", TREAT]


## Calls him away for a group moment. He walks to `point`, looks towards `angle`
## and stays there until dismiss(). False if he cannot leave now.
func invite(point: Vector3, angle: float) -> bool:
	if _person.health.is_dead or _person.controller != self or _is_fleeing():
		return false
	if not _can_reach(point):
		return false
	_drop()
	var stop := Stop.new()
	stop.activity = TREAT
	stop.point = point
	stop.angle = angle
	stop.seconds = INF
	return _begin(stop)


## The group moment is over: back to work.
func dismiss() -> void:
	if activity == TREAT:
		_finish()


## Is he in his place for the group moment?
func is_attending() -> bool:
	return activity == TREAT and state == State.BUSY and _person.controller == self


## A colleague starts a conversation. Afterwards he continues where he was.
func join_chat(other: Routine) -> bool:
	if not can_chat():
		return false
	_partner = other
	_chat_left = CHAT_SECONDS
	state = State.CHATTING
	_show_puffs(false)
	_person.act(CharacterLook.Action.TALK)
	return true


func _physics_process(delta: float) -> void:
	if _person.health.is_dead:
		return
	var scaled := delta * time_scale
	for id in needs:
		needs[id] += rates[id] * scaled
	if _person.controller != self:
		if not _person.take_control(self, 0):
			return
		_person.walk_speed = _base_speed
	if _is_fleeing():
		_flee(delta)
		return
	match state:
		State.IDLE:
			_left -= scaled
			if _left <= 0.0:
				_choose()
		State.WALKING:
			_walk(delta)
		State.BUSY:
			_be_busy(delta)
			if _by_card and _stop != null and _stop.is_base:
				_at_desk(scaled)
				if activity == WORK:
					return # he stays until a need calls him away
			_left -= scaled
			if _left <= 0.0:
				_finish()
		State.CHATTING:
			if _by_card and _stop != null and _stop.is_base:
				_desk_time += scaled # a colleague at his desk: he is still there
			_chat(scaled)


# --- Choosing ---

func _choose() -> void:
	if not _queue.is_empty():
		if not _begin(_queue.pop_front()):
			_left = 0.2
		return
	_feel_tension()
	if role().patrols_in_panic and Nerves.level_of(get_tree()) >= 3 and _begin(_errand_stop(PATROL)):
		return # in a panic he keeps walking
	if _by_card:
		_choose_by_card()
		return
	var base_wanted := role().work_before_break
	if _base_done < base_wanted and _begin(_base_stop()):
		return
	var wishes := needs.keys()
	wishes.sort_custom(func(a: StringName, b: StringName) -> bool: return needs[a] > needs[b])
	for id: StringName in wishes:
		if _begin(_errand_stop(id)):
			_waited = 0.0
			return
		if id == FAVOURITES.get(personality(), &"") and activity == WORK and _waited < PATIENCE:
			_waited += 3.0
			_left = 3.0
			state = State.BUSY
			return
	# Everything taken or unreachable: just keep working, or wait a moment.
	if not _begin(_base_stop()):
		_left = 1.0
		_person.act(CharacterLook.Action.IDLE)


## With a card: an outing if he has sat long enough, otherwise back to his desk.
func _choose_by_card() -> void:
	if _desk_time >= day_plan.min_desk_seconds and _leave_desk():
		return
	if not _begin(_base_stop()):
		_left = 1.0
		_person.act(CharacterLook.Action.IDLE)


## Counts his time at his fixed place and, once a second, sees whether he leaves.
func _at_desk(scaled: float) -> void:
	_desk_time += scaled
	_desk_check -= scaled
	if _desk_check > 0.0 or _desk_time < day_plan.min_desk_seconds:
		return
	_desk_check = 1.0
	if activity == WORK and not _person.is_changing_seat():
		_leave_desk()


## The most pressing need that is due and possible. After max_desk_seconds first
## a need that would be due within min_desk_seconds, and only then anything free.
## False if he stays.
func _leave_desk() -> bool:
	var wishes := needs.keys()
	wishes.sort_custom(func(a: StringName, b: StringName) -> bool: return needs[a] > needs[b])
	for id: StringName in wishes:
		if needs[id] >= 1.0 and id != CHAT and _begin(_errand_stop(id)):
			return true
	if _desk_time < day_plan.max_desk_seconds:
		return false
	var soon := wishes.filter(func(id: StringName) -> bool:
		return id != CHAT and _due_in(id) <= day_plan.min_desk_seconds)
	soon.sort_custom(func(a: StringName, b: StringName) -> bool: return _due_in(a) < _due_in(b))
	for id: StringName in soon:
		if _begin(_errand_stop(id)):
			return true
	var places := day_plan.roam_errands.duplicate()
	for i in range(places.size() - 1, 0, -1):
		var other := _card_rng.randi_range(0, i)
		var kept: StringName = places[i]
		places[i] = places[other]
		places[other] = kept
	for id: StringName in places:
		if _begin(_errand_stop(id)):
			return true
	return false


## Seconds of desk time until need `id` is due; 0 if it already is.
func _due_in(id: StringName) -> float:
	var rate: float = rates.get(id, 0.0)
	if rate <= 0.0:
		return INF
	return maxf(0.0, (1.0 - needs[id]) / rate)


## Under tension people seek each other out: talking becomes an outing for quiet types too.
func _feel_tension() -> void:
	var is_tense := Nerves.level_of(get_tree()) >= 2 and role().feels_tension
	if is_tense and not rates.has(CHAT):
		_seeks_company = true
		rates[CHAT] = COMPANY_RATE
		needs[CHAT] = 30.0
	elif not is_tense and _seeks_company:
		_seeks_company = false
		rates.erase(CHAT)
		needs.erase(CHAT)


## His fixed activity. Null if he has no place.
func _base_stop() -> Stop:
	var stop := _find_base()
	if stop != null:
		stop.is_base = true
	return stop


func _find_base() -> Stop:
	match role().base:
		StaffRole.Base.CLEANING:
			return _next_on_route(CLEAN, CLEAN_SECONDS, CharacterLook.Action.INTERACT)
		StaffRole.Base.GUARD_POST:
			var posts := Spot.of_kind(get_tree(), Spot.Kind.GUARD).filter(_is_usable)
			var post := _free_spot(posts)
			return null if post == null else _spot_stop(GUARD_POST, post, POST_SECONDS, CharacterLook.Action.IDLE)
	if _person.profile == null or _person.profile.desk == &"":
		return null
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.name == _person.profile.desk and _is_usable(spot):
			return _spot_stop(WORK, spot, WORK_SECONDS, CharacterLook.Action.INTERACT)
	# His workplace is unusable: be busy standing somewhere else.
	for id in WITHOUT_DESK:
		var stop := _errand_stop(id)
		if stop != null and _can_reach(stop.point):
			return stop
	return null


func _errand_stop(id: StringName) -> Stop:
	if id == CHAT:
		return _chat_stop()
	if id == PATROL:
		return _next_on_route(PATROL, PATROL_SECONDS, CharacterLook.Action.IDLE)
	var errand := Errand.named(id)
	if errand == null:
		return null
	var spot := _free_spot(Spot.of_kind(get_tree(), errand.kind))
	if spot == null:
		return null
	var seconds := errand.seconds_at(spot) * (_tempo if _by_card else 1.0)
	return _spot_stop(id, spot, seconds, errand.action)


func _spot_stop(id: StringName, spot: Spot, seconds: float, action: CharacterLook.Action) -> Stop:
	var stop := Stop.new()
	stop.activity = id
	stop.spot = spot
	stop.point = spot.global_position
	stop.angle = spot.global_rotation.y
	stop.action = action
	stop.seconds = seconds
	stop.seat = _workstation_at(spot)
	if stop.seat != null:
		stop.action = CharacterLook.Action.TYPE
		return stop
	stop.chair = spot.get_node_or_null("Seat") as Node3D
	if stop.chair != null:
		stop.action = CharacterLook.Action.SIT
	return stop


func _workstation_at(spot: Spot) -> Workstation:
	var best: Workstation = null
	var nearest := WORKSTATION_DISTANCE
	for node: Node3D in get_tree().get_nodes_in_group("workstations"):
		var distance := node.global_position.distance_to(spot.global_position)
		if node is Workstation and distance < nearest:
			nearest = distance
			best = node
	return best


## False if the chair or computer is broken, or if a body lies there.
func _is_usable(spot: Spot) -> bool:
	var workstation := _workstation_at(spot)
	if workstation != null:
		for part: String in ["Chair", "Computer"]:
			var node := workstation.get_node_or_null(part)
			if node == null or node.is_in_group("broken"):
				return false
	return not _has_body(spot.global_position, 0.8) and _is_chair_free(spot)


func _has_body(point: Vector3, radius: float) -> bool:
	for person: Person in get_tree().get_nodes_in_group("people"):
		if person.health.is_dead and _flat(person.global_position - point) < radius:
			return true
	return false


## Nobody sits on a chair with a body slumped in it.
func _is_chair_free(spot: Spot) -> bool:
	var chair := spot.get_node_or_null("Seat") as Node3D
	return chair == null or not _has_body(chair.global_position, 0.7)


## The nearest free place. Where he already stands does not count, so a
## guard changes post by himself.
func _free_spot(spots: Array[Spot]) -> Spot:
	var here := _stop.spot if _stop != null else null
	var best: Spot = null
	for spot in spots:
		if spot == here or spot.out_of_order or not spot.is_free() or not _is_chair_free(spot):
			continue
		if best == null or _distance(spot.global_position) < _distance(best.global_position):
			best = spot
	return best


func _next_on_route(id: StringName, seconds: float, action: CharacterLook.Action) -> Stop:
	if _route.is_empty() and _has_paths():
		_plan_route()
	if _route.is_empty():
		return null
	var stop := _route[_route_index % _route.size()]
	_route_index += 1
	stop.activity = id
	stop.seconds = seconds
	stop.action = action
	return stop


## Round past all rooms, clockwise. In a room with a
## CLEANING spot the cleaner goes there, otherwise roughly to the centre.
func _plan_route() -> void:
	var cleaning := role().base == StaffRole.Base.CLEANING
	var center := Vector3.ZERO
	var rooms := get_tree().get_nodes_in_group("rooms")
	var done: Array[Room] = []
	if cleaning:
		for spot in Spot.of_kind(get_tree(), Spot.Kind.CLEANING):
			_route.append(_spot_stop(CLEAN, spot, 0.0, CharacterLook.Action.IDLE))
			done.append(Room.at(get_tree(), spot.global_position))
	for room: Room in rooms:
		center += room.global_position / rooms.size()
		if not done.has(room):
			var stop := Stop.new()
			stop.point = _open_point(room, 1.0 if cleaning else -1.0)
			_route.append(stop)
	_route.sort_custom(func(a: Stop, b: Stop) -> bool:
		return atan2(a.point.z - center.z, a.point.x - center.x) \
				< atan2(b.point.z - center.z, b.point.x - center.x))
	# Start at the place he is closest to now.
	for i in _route.size():
		if _distance(_route[i].point) < _distance(_route[_route_index].point):
			_route_index = i


## A point in the room where nobody else has a fixed place.
func _open_point(room: Room, side: float) -> Vector3:
	var best := room.global_position
	var best_space := -1.0
	for offset: Vector2 in [Vector2(0.12, 0.1), Vector2(-0.12, 0.1), Vector2(0.25, 0.25),
			Vector2(-0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, -0.25)]:
		var place := offset * room.size * side
		var point := _person.nearest_walkable(room.to_global(Vector3(place.x, 0.0, place.y)))
		if not room.contains(point):
			continue
		var space := 1.5
		for spot in room.spots():
			space = minf(space, spot.global_position.distance_to(point))
		if space > best_space:
			best = point
			best_space = space
	return best


# --- Walking and being busy ---

## Sets off. False if the place is taken or unreachable.
func _begin(stop: Stop) -> bool:
	if stop == null or not _can_reach(stop.point):
		return false
	if stop.spot != null and not stop.spot.claim(_person):
		return false
	_release_spot(stop.spot)
	_stop = stop
	_left = stop.seconds
	if stop.activity == PATROL and activity != PATROL:
		for i in PATROL_STOPS - 1:
			_queue.append(_next_on_route(PATROL, stop.seconds, stop.action))
	_set_activity(stop.activity)
	_approach()
	return true


func _approach() -> void:
	state = State.WALKING
	_still_time = 0.0
	_fidget_left = 4.0
	_glancing = false
	if _stop.is_base and _stop.spot != null and not _is_usable(_stop.spot):
		_fail()
	else:
		_go()


func _go() -> void:
	if _stop.seat != null:
		_person.sit_down(_stop.seat.occupy(), _stop.action)
	elif _stop.chair != null:
		_person.sit_down(_stop.chair.global_transform, _stop.action)
	else:
		_person.walk_to(_stop.point)


func _walk(delta: float) -> void:
	if _stop.colleague != null and not _can_join(_stop.colleague):
		_fail()
		return
	if _person.is_changing_seat() or _person.look.is_busy():
		return
	if _stop.is_base and _stop.spot != null and not _person.is_seated and not _is_usable(_stop.spot):
		_fail() # broke on the way
		return
	if _stop.spot != null and _stop.spot.out_of_order and Errand.named(_stop.activity) != null:
		_fail() # out of order on the way: choose something else
		return
	if _stop.is_sitting():
		if _person.is_seated:
			_settle()
			return
	elif not _person.is_walking and _distance(_stop.point) < 0.5:
		_settle()
		return
	if _glance(delta):
		return
	if not _person.is_walking:
		_go() # something made him stop
	if _is_stuck(delta):
		_fail()


## Jumpy people keep looking back on the way. When nerves
## are tense, everyone does that now and then.
func _glance(delta: float) -> bool:
	var tension := Nerves.level_of(get_tree())
	if personality() != StaffProfile.Personality.PANICKER and tension == 0:
		return false
	_fidget_left -= delta
	if _glancing:
		if _fidget_left > 0.0:
			return true
		_glancing = false
		_fidget_left = 3.5 if personality() == StaffProfile.Personality.PANICKER else randf_range(4.0, 8.0) - tension
		_go()
	elif _fidget_left <= 0.0:
		_glancing = true
		_fidget_left = 0.8
		_person.stop()
		_person.face(_person.rotation.y + 2.6)
		return true
	return false


func _settle() -> void:
	_failures = 0
	if _stop.colleague != null:
		_start_chat(_stop.colleague)
		return
	state = State.BUSY
	_fidget_left = 0.6
	if _stop.is_sitting():
		return
	if not is_nan(_stop.angle):
		_person.face(_stop.angle)
	_person.act(_stop.action)
	_show_puffs(_stop.activity == &"smoke")


func _be_busy(delta: float) -> void:
	if _stop.is_sitting():
		if not _person.is_seated:
			_approach()
		return
	if _distance(_stop.point) > 1.0: # pushed away or slipped
		_approach()
		return
	if activity == TREAT:
		return
	_fidget_left -= delta
	if _fidget_left > 0.0 or _person.look.is_busy():
		return
	var angle := _stop.angle if not is_nan(_stop.angle) else _person.rotation.y
	if personality() == StaffProfile.Personality.PANICKER:
		_fidget_left = 1.1
		_glancing = not _glancing
		_person.face(angle + (1.3 if _glancing else -1.3))
	elif _stop.action in CharacterLook.ONE_SHOTS:
		_fidget_left = 2.0
		_person.act(_stop.action)
	elif _stop.activity in [PATROL, GUARD_POST]:
		_fidget_left = 1.4 if _stop.activity == PATROL else 4.0
		_glancing = not _glancing
		_person.face(angle + (0.9 if _glancing else -0.9))


func _finish() -> void:
	if needs.has(activity) and _queue.is_empty():
		needs[activity] = 0.0
		if _by_card:
			# Whims: the next time comes earlier or later, at most whims_spread either way.
			needs[activity] = _card_rng.randf_range(-_whims_spread, _whims_spread)
	if _by_card and not _stop.is_base:
		_desk_time = 0.0
	if _stop.is_base:
		_base_done += 1
	else:
		_base_done = 0
	_show_puffs(false)
	state = State.IDLE
	_left = 0.0


## This does not work now. Let go and try something else.
func _fail() -> void:
	if needs.has(activity):
		needs[activity] *= 0.5
	_failures += 1
	_release_spot()
	_person.stop()
	state = State.IDLE
	_left = 0.5
	if _failures >= 2:
		var free := _person.nearest_walkable(_person.global_position)
		if free.distance_to(_person.global_position) > 0.15:
			_person.shift_to(free)


func _is_stuck(delta: float) -> bool:
	if _person.global_position.distance_to(_last_position) > 0.3:
		_last_position = _person.global_position
		_still_time = 0.0
	_still_time += delta
	return _still_time > STUCK_SECONDS


## Has navigation been baked yet? In a room without navigation he walks straight ahead.
func _has_paths() -> bool:
	var map := _person.agent.get_navigation_map()
	return NavigationServer3D.map_get_regions(map).is_empty() \
			or NavigationServer3D.map_get_closest_point(map, _person.global_position) != Vector3.ZERO


func _can_reach(point: Vector3) -> bool:
	var map := _person.agent.get_navigation_map()
	if NavigationServer3D.map_get_regions(map).is_empty():
		return true # room without navigation: straight ahead
	var path := NavigationServer3D.map_get_path(map, _person.global_position, point, true)
	return not path.is_empty() and _flat(path[-1] - point) < 0.5


func _distance(point: Vector3) -> float:
	return _flat(_person.global_position - point)


func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


func _set_activity(id: StringName) -> void:
	if activity != id:
		activity = id
		activity_changed.emit(id)


func _release_spot(keep: Spot = null) -> void:
	if _stop != null and _stop.spot != null and _stop.spot != keep:
		_stop.spot.release(_person)


## Puffs of smoke, so that you recognise a smoker from far away.
func _show_puffs(on: bool) -> void:
	if _puffs == null:
		if not on:
			return
		_puffs = SMOKE_PUFFS.instantiate()
		_puffs.position = Vector3(0.1, 1.55, -0.3)
		_person.add_child(_puffs)
	_puffs.emitting = on


# --- Talking ---

func _can_join(other: Routine) -> bool:
	return is_instance_valid(other) and other.can_chat()


## The nearest colleague standing still, and preferably not the same one every time.
func _chat_stop() -> Stop:
	var best: Routine = null
	var best_score := INF
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var other := Routine.of(person)
		if person == _person or not _can_join(other):
			continue
		# Whoever is already gone before he gets there is skipped.
		if other._left / time_scale < _distance(person.global_position) / _base_speed + 1.0:
			continue
		var score := _distance(person.global_position) + (30.0 if other == _last_partner else 0.0)
		if score < best_score:
			best = other
			best_score = score
	if best == null:
		return null
	var stop := Stop.new()
	stop.activity = CHAT
	stop.colleague = best
	stop.point = _point_beside(best._person.global_position)
	return stop


func _point_beside(center: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in 8:
		var point := center + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * CHAT_DISTANCE
		if _person.nearest_walkable(point).distance_to(point) < 0.15 \
				and _distance(point) < _distance(best):
			best = point
	return best if best.is_finite() else _person.nearest_walkable(center)


func _start_chat(other: Routine) -> void:
	if not other.join_chat(self):
		_fail()
		return
	_partner = other
	_last_partner = other
	_chat_left = CHAT_SECONDS
	state = State.CHATTING
	_person.act(CharacterLook.Action.TALK)


func _chat(delta: float) -> void:
	_chat_left -= delta
	if _chat_left <= 0.0 or not is_instance_valid(_partner) or _partner._partner != self:
		_end_chat()
		return
	var offset := _partner._person.global_position - _person.global_position
	_person.face(atan2(-offset.x, -offset.z))


func _end_chat() -> void:
	_partner = null
	if _stop.colleague != null:
		_finish()
	else:
		_approach() # back to what he was busy with


# --- Fright and control ---

func _on_accident_struck(accident: Accident, _victims: Array[Node3D]) -> void:
	if personality() != StaffProfile.Personality.PANICKER \
			or _distance(accident.global_position) > FRIGHT_DISTANCE:
		return
	if not _person.take_control(self, FRIGHT_PRIORITY):
		return
	var shelter := _shelter(accident.global_position)
	_drop()
	_stop = Stop.new()
	_stop.point = shelter
	_person.feel(self, Person.State.FRIGHTENED)
	_left = 4.0
	_still_time = 0.0
	_set_activity(FLEE)
	_person.walk_speed = FLEE_SPEED
	_person.walk_to(shelter)
	_person.look.play(CharacterLook.Action.STARTLE)


## To his desk, or to the corridor if it happened right there.
func _shelter(danger: Vector3) -> Vector3:
	var places: Array[Vector3] = []
	var desk := _base_stop()
	if desk != null:
		places.append(desk.point)
	for lift in Spot.of_kind(get_tree(), Spot.Kind.LIFT):
		places.append(lift.global_position)
	for place in places:
		if _flat(place - danger) > 4.0 and _can_reach(place):
			return place
	var away := _person.global_position - danger
	away.y = 0.0
	return _person.nearest_walkable(_person.global_position + away.normalized() * 5.0)


func _flee(delta: float) -> void:
	if _person.is_changing_seat() or _person.look.is_busy():
		return
	if _person.is_walking and not _is_stuck(delta):
		return
	# Arrived: look around jumpily for a moment.
	_person.stop()
	_left -= delta
	_fidget_left -= delta
	if _fidget_left <= 0.0:
		_fidget_left = 0.7
		_person.face(_person.rotation.y + (2.0 if _glancing else -1.6))
		_glancing = not _glancing
	if _left <= 0.0:
		_person.walk_speed = _base_speed
		_person.take_control(self, 0)
		_base_done = 0
		_person.calm_down(self)
		state = State.IDLE


## Lets go of everything he was busy with.
func _drop() -> void:
	_release_spot()
	_stop = null
	_partner = null
	_queue.clear()
	_glancing = false
	_show_puffs(false)
	_person.calm_down(self)
	state = State.IDLE
	_left = 0.0


## Running for shelter from an accident: that is the person's state, not a step of his own.
func _is_fleeing() -> bool:
	return _person.state == Person.State.FRIGHTENED


func _on_control_changed(holder: Object) -> void:
	if holder == self or holder == null:
		return
	_drop()
	_person.stop()
	_person.walk_speed = _base_speed
	_set_activity(&"")


func _on_died() -> void:
	_drop()
	_set_activity(&"")
