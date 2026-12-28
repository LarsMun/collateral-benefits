class_name Routine
extends Node
## Dagritme van een Person (de ouder van deze node). Hij werkt op zijn vaste plek
## en maakt daartussen uitstapjes. Elke behoefte stijgt gelijkmatig en de hoogste
## wint, dus wie hem volgt, herkent na een paar minuten het patroon.

## Hij begint aan iets anders. Leeg: iemand anders bestuurt hem.
signal activity_changed(activity: StringName)

enum State { IDLE, WALKING, BUSY, CHATTING, FLEEING }

const WORK := &"work"
const CHAT := &"chat"
const PATROL := &"patrol"
const CLEAN := &"clean"
const GUARD_POST := &"guard_post"
const FLEE := &"flee"
## Uitgenodigd bij de taart, zie TreatBreak.
const TREAT := &"treat"

## Uitstapjes naar een Spot: soort, duur in seconden en wat hij daar doet.
const ERRANDS: Dictionary[StringName, Dictionary] = {
	&"coffee": {"kind": Spot.Kind.COFFEE, "seconds": 7.0, "action": CharacterLook.Action.DRINK},
	&"lunch": {"kind": Spot.Kind.LUNCH, "seconds": 14.0, "action": CharacterLook.Action.DRINK},
	&"copier": {"kind": Spot.Kind.COPIER, "seconds": 8.0, "action": CharacterLook.Action.INTERACT},
	&"toilet": {"kind": Spot.Kind.TOILET, "seconds": 10.0, "action": CharacterLook.Action.IDLE},
	&"meeting": {"kind": Spot.Kind.MEETING, "seconds": 14.0, "action": CharacterLook.Action.TALK},
	&"window": {"kind": Spot.Kind.WINDOW, "seconds": 9.0, "action": CharacterLook.Action.IDLE},
	&"smoke": {"kind": Spot.Kind.SMOKE, "seconds": 12.0, "action": CharacterLook.Action.IDLE},
}
## Waar iemand met die persoonlijkheid steeds naar terugkeert.
const FAVOURITES: Dictionary[StaffProfile.Personality, StringName] = {
	StaffProfile.Personality.COFFEE: &"coffee",
	StaffProfile.Personality.SMOKER: &"smoke",
	StaffProfile.Personality.TALKER: CHAT,
}
## Hier staat iemand van wie de werkplek onbruikbaar is.
const WITHOUT_DESK: Array[StringName] = [&"window", &"meeting", &"coffee"]
const FAVOURITE_RATE := 2.5
const COMPANY_RATE := 2.0
const WORK_SECONDS := 13.0
const POST_SECONDS := 18.0
const CLEAN_SECONDS := 6.0
const PATROL_SECONDS := 2.5
const CHAT_SECONDS := 8.0
const PATROL_STOPS := 4
## Zoveel plekken doet de schoonmaker voordat hij pauze neemt.
const CLEAN_BEFORE_BREAK := 4

const WORKSTATION_DISTANCE := 1.2
const CHAT_DISTANCE := 1.25
const FRIGHT_DISTANCE := 9.0
const FRIGHT_PRIORITY := 20
const FLEE_SPEED := 3.6
## Zo lang werkt hij door als zijn favoriete uitstapje bezet is.
const PATIENCE := 15.0
## Zo lang mag hij stilstaan terwijl hij hoort te lopen.
const STUCK_SECONDS := 2.5

const SMOKE_PUFFS := preload("res://people/staff/cigarette_smoke.tscn")

## Eén plek waar hij iets gaat doen.
class Stop:
	var activity: StringName
	var spot: Spot
	var point: Vector3
	var angle: float = NAN
	var action := CharacterLook.Action.IDLE
	var seconds: float = 0.0
	var seat: Workstation
	## Gewone stoel bij een Spot (kind "Seat"), zoals bij overleg en lunch.
	var chair: Node3D
	var colleague: Routine
	## Vaste bezigheid (of de vervanging daarvan), geen uitstapje.
	var is_base: bool = false

	func is_sitting() -> bool:
		return seat != null or chair != null


## Versnelt wachten en behoeften, voor tests. Lopen blijft even snel.
@export var time_scale: float = 1.0

## Snelheid waarmee elke behoefte stijgt. Alleen wat hierin staat, doet hij.
var rates: Dictionary[StringName, float] = {}
var needs: Dictionary[StringName, float] = {}
var state := State.IDLE
var activity: StringName = &""

var _person: Person
var _base_speed: float
var _stop: Stop
## Wat er nog over is van de huidige plek of van het wachten.
var _left: float = 0.0
var _queue: Array[Stop] = []
## Vast rondje langs de ruimtes, voor de schoonmaker en de bewaker.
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


## Legt vast welke uitstapjes hij maakt; de eerste komt het eerst. Wat bij zijn
## persoonlijkheid hoort, komt er vanzelf bij en stijgt sneller.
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


func personality() -> StaffProfile.Personality:
	return _person.profile.personality if _person.profile != null else StaffProfile.Personality.NONE


func job() -> StaffProfile.Job:
	return _person.profile.job if _person.profile != null else StaffProfile.Job.EMPLOYEE


## Zet hem meteen aan het werk op zijn vaste plek, zonder erheen te lopen.
## `part` is het deel van de werktijd dat hij nog voor zich heeft.
func start_at_base(part: float = 1.0) -> void:
	var stop: Stop = null
	if job() == StaffProfile.Job.CLEANER:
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
	if stop.seat != null:
		_person.sit_at(stop.seat.occupy(), stop.action)
	else:
		_person.global_position = stop.point
		if not is_nan(stop.angle):
			_person.global_rotation.y = stop.angle
		_person.reset_physics_interpolation()
	_set_activity(stop.activity)
	_settle()


## Staat of zit hij ergens rustig, zodat een collega hem kan aanspreken?
func can_chat() -> bool:
	return state == State.BUSY and _person.controller == self \
			and not _person.is_changing_seat() and activity not in [&"toilet", TREAT]


## Roept hem weg voor een groepsmoment. Hij loopt naar `point`, kijkt naar `angle`
## en blijft daar tot dismiss(). Onwaar als hij nu niet weg kan.
func invite(point: Vector3, angle: float) -> bool:
	if _person.health.is_dead or _person.controller != self or state == State.FLEEING:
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


## Het groepsmoment is voorbij: weer aan het werk.
func dismiss() -> void:
	if activity == TREAT:
		_finish()


## Staat hij op zijn plek bij het groepsmoment?
func is_attending() -> bool:
	return activity == TREAT and state == State.BUSY and _person.controller == self


## Een collega begint een gesprek. Daarna gaat hij verder waar hij was.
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
	match state:
		State.IDLE:
			_left -= scaled
			if _left <= 0.0:
				_choose()
		State.WALKING:
			_walk(delta)
		State.BUSY:
			_be_busy(delta)
			_left -= scaled
			if _left <= 0.0:
				_finish()
		State.CHATTING:
			_chat(scaled)
		State.FLEEING:
			_flee(delta)


# --- Kiezen ---

func _choose() -> void:
	if not _queue.is_empty():
		if not _begin(_queue.pop_front()):
			_left = 0.2
		return
	_feel_tension()
	if job() == StaffProfile.Job.GUARD and Nerves.level_of(get_tree()) >= 3 and _begin(_errand_stop(PATROL)):
		return # bij paniek blijft hij lopen
	var base_wanted := CLEAN_BEFORE_BREAK if job() == StaffProfile.Job.CLEANER else 1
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
	# Alles bezet of onbereikbaar: gewoon doorwerken, of even wachten.
	if not _begin(_base_stop()):
		_left = 1.0
		_person.act(CharacterLook.Action.IDLE)


## Bij spanning zoekt men elkaar op: praten wordt ook voor stille types een uitstapje.
func _feel_tension() -> void:
	var is_tense := Nerves.level_of(get_tree()) >= 2 and job() == StaffProfile.Job.EMPLOYEE
	if is_tense and not rates.has(CHAT):
		_seeks_company = true
		rates[CHAT] = COMPANY_RATE
		needs[CHAT] = 30.0
	elif not is_tense and _seeks_company:
		_seeks_company = false
		rates.erase(CHAT)
		needs.erase(CHAT)


## Zijn vaste bezigheid. Null als hij geen plek heeft.
func _base_stop() -> Stop:
	var stop := _find_base()
	if stop != null:
		stop.is_base = true
	return stop


func _find_base() -> Stop:
	match job():
		StaffProfile.Job.CLEANER:
			return _next_on_route(CLEAN, CLEAN_SECONDS, CharacterLook.Action.INTERACT)
		StaffProfile.Job.GUARD:
			var posts := Spot.of_kind(get_tree(), Spot.Kind.GUARD).filter(_is_usable)
			var post := _free_spot(posts)
			return null if post == null else _spot_stop(GUARD_POST, post, POST_SECONDS, CharacterLook.Action.IDLE)
	if _person.profile == null or _person.profile.desk == &"":
		return null
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		if spot.name == _person.profile.desk and _is_usable(spot):
			return _spot_stop(WORK, spot, WORK_SECONDS, CharacterLook.Action.INTERACT)
	# Zijn werkplek is onbruikbaar: ergens anders druk staan te zijn.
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
	var errand := ERRANDS[id]
	var spot := _free_spot(Spot.of_kind(get_tree(), errand["kind"]))
	return null if spot == null else _spot_stop(id, spot, errand["seconds"], errand["action"])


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


## Onwaar als de stoel of computer kapot is, of als er een dode ligt.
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


## Op een stoel waar een dode in hangt, gaat niemand zitten.
func _is_chair_free(spot: Spot) -> bool:
	var chair := spot.get_node_or_null("Seat") as Node3D
	return chair == null or not _has_body(chair.global_position, 0.7)


## De dichtstbijzijnde vrije plek. Waar hij al staat telt niet mee, dan wisselt
## een bewaker vanzelf van post.
func _free_spot(spots: Array[Spot]) -> Spot:
	var here := _stop.spot if _stop != null else null
	var best: Spot = null
	for spot in spots:
		if spot == here or not spot.is_free() or not _is_chair_free(spot):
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


## Rondje langs alle ruimtes, met de klok mee. In een ruimte met een
## CLEANING-spot gaat de schoonmaker daarheen, anders ongeveer naar het midden.
func _plan_route() -> void:
	var cleaning := job() == StaffProfile.Job.CLEANER
	var center := Vector3.ZERO
	var rooms := get_tree().get_nodes_in_group("rooms")
	var done: Array[OfficeRoom] = []
	if cleaning:
		for spot in Spot.of_kind(get_tree(), Spot.Kind.CLEANING):
			_route.append(_spot_stop(CLEAN, spot, 0.0, CharacterLook.Action.IDLE))
			done.append(OfficeRoom.at(get_tree(), spot.global_position))
	for room: OfficeRoom in rooms:
		center += room.global_position / rooms.size()
		if not done.has(room):
			var stop := Stop.new()
			stop.point = _open_point(room, 1.0 if cleaning else -1.0)
			_route.append(stop)
	_route.sort_custom(func(a: Stop, b: Stop) -> bool:
		return atan2(a.point.z - center.z, a.point.x - center.x) \
				< atan2(b.point.z - center.z, b.point.x - center.x))
	# Begin bij de plek waar hij nu het dichtst bij is.
	for i in _route.size():
		if _distance(_route[i].point) < _distance(_route[_route_index].point):
			_route_index = i


## Een punt in de ruimte waar niemand anders een vaste plek heeft.
func _open_point(room: OfficeRoom, side: float) -> Vector3:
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


# --- Lopen en bezig zijn ---

## Gaat op weg. Onwaar als de plek bezet of onbereikbaar is.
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
		_fail() # onderweg kapotgegaan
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
		_go() # iets heeft hem laten stoppen
	if _is_stuck(delta):
		_fail()


## Schichtige mensen kijken onderweg telkens achterom. Zijn de zenuwen
## gespannen, dan doet iedereen dat weleens.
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
	if _distance(_stop.point) > 1.0: # weggeduwd of uitgegleden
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
	if _stop.is_base:
		_base_done += 1
	else:
		_base_done = 0
	_show_puffs(false)
	state = State.IDLE
	_left = 0.0


## Dit lukt nu niet. Laat los en probeer iets anders.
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


## Zijn de looproutes al berekend? In een ruimte zonder routes loopt hij rechtuit.
func _has_paths() -> bool:
	var map := _person.agent.get_navigation_map()
	return NavigationServer3D.map_get_regions(map).is_empty() \
			or NavigationServer3D.map_get_closest_point(map, _person.global_position) != Vector3.ZERO


func _can_reach(point: Vector3) -> bool:
	var map := _person.agent.get_navigation_map()
	if NavigationServer3D.map_get_regions(map).is_empty():
		return true # ruimte zonder looproutes: rechtuit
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


## Rookwolkjes, zodat je een roker van ver herkent.
func _show_puffs(on: bool) -> void:
	if _puffs == null:
		if not on:
			return
		_puffs = SMOKE_PUFFS.instantiate()
		_puffs.position = Vector3(0.1, 1.55, -0.3)
		_person.add_child(_puffs)
	_puffs.emitting = on


# --- Praten ---

func _can_join(other: Routine) -> bool:
	return is_instance_valid(other) and other.can_chat()


## De dichtstbijzijnde collega die stilstaat, en liefst niet steeds dezelfde.
func _chat_stop() -> Stop:
	var best: Routine = null
	var best_score := INF
	for person: Person in get_tree().get_nodes_in_group("staff"):
		var other := Routine.of(person)
		if person == _person or not _can_join(other):
			continue
		# Wie al weg is voordat hij er aankomt, slaat hij over.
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
		_approach() # terug naar waar hij mee bezig was


# --- Schrikken en besturing ---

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
	state = State.FLEEING
	_left = 4.0
	_still_time = 0.0
	_set_activity(FLEE)
	_person.walk_speed = FLEE_SPEED
	_person.walk_to(shelter)
	_person.look.play(CharacterLook.Action.STARTLE)


## Naar zijn bureau, of naar de gang als het daar juist gebeurde.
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
	# Aangekomen: nog even schichtig om zich heen kijken.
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
		state = State.IDLE


## Laat alles los waar hij mee bezig was.
func _drop() -> void:
	_release_spot()
	_stop = null
	_partner = null
	_queue.clear()
	_glancing = false
	_show_puffs(false)
	state = State.IDLE
	_left = 0.0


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
