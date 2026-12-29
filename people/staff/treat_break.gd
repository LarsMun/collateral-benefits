class_name TreatBreak
extends Node
## The treat moment. The AI announces it, a few employees stand in a
## half circle around the cake, clap, take a piece and go back to
## work. Put one in the level; the place follows from the Spots of kind CAKE.
## On every bite it calls "on_bite" on the group "cake", with who has already eaten.

signal announced
## Everyone who is there stands ready.
signal gathered(guests: Array[Person])
signal bitten(eaters: Array[Person])
signal ended

enum Stage { WAITING, ANNOUNCED, GATHERING, CHEERING, EATING, CLOSED }


const OPENING_MINUTES := 14 * 60
const DURATION_MINUTES := 2
const RING_RADIUS := 1.65
## They stand no further apart than this, in degrees on the circle.
const RING_STEP := 26.0
## From the place in front of the table to the centre of the cake.
const CAKE_DISTANCE := 1.25
## Whoever is not there by then does not eat along.
const GATHER_SECONDS := 45.0
const CHEER_SECONDS := 5.0
const BITES := 2
## This long after entering a birthday there is cake, if that is sooner than
## planned. Enough to walk from security to the canteen.
const BIRTHDAY_LEAD := 50.0
const CLIPS: Array[StringName] = [CakeClips.CLAP, CakeClips.EAT, CakeClips.BURP, CakeClips.LAUGH]

class Guest:
	## May have been freed in the meantime, see _is_alive.
	var person: Person
	var place: Vector3
	var plate: Node3D


@export var first_after: float = 120.0
## Time from the start of one to the start of the next.
@export var interval_min: float = 210.0
@export var interval_max: float = 240.0
## The announcement comes this long in advance.
@export var notice: float = 15.0
@export var guests_min: int = 4
@export var guests_max: int = 5
## 0: different every time.
@export var random_seed: int = 0

var stage := Stage.WAITING
## Who has taken a bite at this moment.
var eaters: Array[Person] = []
## Whom the cake is for, or null. He is always there and eats first.
var honoured: Person

var _clock: float = 0.0
var _next: float
var _stage_time: float = 0.0
var _retry_left: float = 0.0
var _bites: int = 0
var _round: int = 0
var _target_missed: bool = false
var _honoured_leads: bool = false
var _guests: Array[Guest] = []
var _rng := RandomNumberGenerator.new()

@onready var _song := AudioStreamPlayer3D.new()


func _ready() -> void:
	add_to_group("treat_break")
	if random_seed != 0:
		_rng.seed = random_seed
	_next = first_after
	_song.stream = preload("res://office/accidents/cake/song.wav")
	_song.unit_size = 9.0
	_song.max_distance = 45.0
	add_child(_song)
	for model in CharacterParts.available_models():
		CakeClips.library(model)


## No more cake: everyone leaves and there is no next time.
func close() -> void:
	if stage == Stage.CLOSED:
		return
	_finish()
	stage = Stage.CLOSED
	_announce(Texts.one("TREAT_CLOSED"))


## Can someone still have a birthday now? Not if they are already on their way.
func can_celebrate() -> bool:
	return stage in [Stage.WAITING, Stage.ANNOUNCED]


## This person has a birthday. The cake moment comes sooner, never later.
func celebrate(person: Person) -> void:
	if not can_celebrate():
		return
	honoured = person
	_next = minf(_next, _clock + BIRTHDAY_LEAD)


## Centre of the cake, on the floor.
func center() -> Vector3:
	var spots := Spot.of_kind(get_tree(), Spot.Kind.CAKE)
	var middle := Vector3.ZERO
	for spot in spots:
		middle += spot.global_position / spots.size()
	return middle + _toward_cake() * CAKE_DISTANCE


## Places in a half circle in front of the table, from left to right. Where a wall
## or table stands, nobody comes.
func ring(count: int) -> Array[Vector3]:
	var middle := center()
	var back := -_toward_cake()
	var low := INF
	var high := -INF
	for degrees in range(-80, 81, 4):
		if _is_open(middle + back.rotated(Vector3.UP, deg_to_rad(degrees)) * RING_RADIUS):
			low = minf(low, degrees)
			high = maxf(high, degrees)
	var result: Array[Vector3] = []
	if count <= 0 or low > high:
		return result
	var step := minf((high - low) / maxi(count - 1, 1), RING_STEP)
	var half := step * (count - 1) / 2.0
	var middle_angle := clampf(0.0, minf(low + half, high - half), maxf(low + half, high - half))
	for i in count:
		var angle := deg_to_rad(middle_angle - half + step * i)
		result.append(middle + back.rotated(Vector3.UP, angle) * RING_RADIUS)
	return result


## Who is in his place now.
func attending() -> Array[Person]:
	var result: Array[Person] = []
	for guest in _guests:
		if _is_present(guest.person):
			result.append(guest.person)
	return result


func _physics_process(delta: float) -> void:
	if stage == Stage.CLOSED:
		return
	_clock += delta
	_stage_time += delta
	match stage:
		Stage.WAITING:
			if _clock >= _next - notice:
				_invite()
		Stage.ANNOUNCED:
			if _clock >= _next:
				_call_guests()
		Stage.GATHERING:
			_gather(delta)
		Stage.CHEERING:
			_forget_leavers()
			if _stage_time >= CHEER_SECONDS:
				_start_eating()
		Stage.EATING:
			_forget_leavers()
			_eat()


# --- Course ---

func _invite() -> void:
	if Spot.of_kind(get_tree(), Spot.Kind.CAKE).is_empty():
		_plan_next()
		return
	_enter(Stage.ANNOUNCED)
	var from := OPENING_MINUTES + ceili(_next / 60.0)
	var values := {"from": _time_text(from), "until": _time_text(from + DURATION_MINUTES)}
	if _is_alive(honoured):
		values["name"] = honoured.display_name
	var texts := Texts.all("TREAT_BIRTHDAY" if values.has("name") else "TREAT_INVITATION", values)
	_announce(texts[_round % texts.size()])
	_round += 1
	announced.emit()


func _call_guests() -> void:
	_enter(Stage.GATHERING)
	_retry_left = 0.0
	eaters.clear()
	var chosen := _choose_guests()
	var places := ring(chosen.size())
	for i in mini(chosen.size(), places.size()):
		var guest := Guest.new()
		guest.person = chosen[i]
		guest.place = places[i]
		_guests.append(guest)


## Random, but the target never misses twice in a row.
func _choose_guests() -> Array[Person]:
	var pool: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		# The guard stays at his post; the handyman is external and has no right to cake.
		var is_excluded := person.profile != null \
				and person.profile.job in [StaffProfile.Job.GUARD, StaffProfile.Job.HANDYMAN]
		if not person.health.is_dead and not is_excluded and Routine.of(person) != null:
			pool.append(person)
	for i in range(pool.size() - 1, 0, -1):
		var other := _rng.randi_range(0, i)
		var kept := pool[i]
		pool[i] = pool[other]
		pool[other] = kept
	var guests := pool.slice(0, _rng.randi_range(guests_min, guests_max))
	var target := _target()
	if target != null:
		if _target_missed and pool.has(target) and not guests.has(target):
			guests[_rng.randi_range(0, guests.size() - 1)] = target
	if pool.has(honoured) and not guests.has(honoured):
		var others := guests.filter(func(person: Person) -> bool: return person != target)
		if others.is_empty():
			guests.append(honoured)
		else:
			guests[guests.find(others[0])] = honoured
	if target != null:
		_target_missed = not guests.has(target)
	return guests


func _gather(delta: float) -> void:
	_retry_left -= delta
	if _retry_left <= 0.0:
		_retry_left = 1.0
		_call_missing()
	var present := attending().size()
	if _guests.is_empty():
		_finish()
	elif present == _guests.size() or _stage_time >= GATHER_SECONDS * (2.0 if _awaits_honoured() else 1.0):
		if present == 0:
			_finish()
			return
		_forget_leavers()
		_start_cheering()


## They do not just start without the birthday person.
func _awaits_honoured() -> bool:
	return _is_alive(honoured) and not _is_present(honoured)


## Whoever is not on his way yet or dropped out on the way gets a reminder.
func _call_missing() -> void:
	_guests = _guests.filter(func(guest: Guest) -> bool: return _is_alive(guest.person))
	for guest in _guests:
		var routine := Routine.of(guest.person)
		if routine.activity != Routine.TREAT:
			var offset := center() - guest.place
			routine.invite(guest.place, atan2(-offset.x, -offset.z))


func _start_cheering() -> void:
	_enter(Stage.CHEERING)
	var guests := attending()
	for person in guests:
		CakeClips.play(person.look, CakeClips.CLAP, 0.25, _rng.randf_range(0.92, 1.08), _rng.randf_range(0.0, 0.3))
	_song.global_position = center() + Vector3.UP
	_song.play()
	var speaker := guests[_rng.randi_range(0, guests.size() - 1)]
	if guests.has(honoured):
		if speaker == honoured:
			speaker = guests[guests.find(honoured) - 1] # nobody sings for himself
		Speech.say(speaker, Texts.pick("TREAT_CHEER_BIRTHDAY", {"name": honoured.display_name}), 3.0)
	else:
		var cheers := Texts.all("TREAT_CHEER")
		Speech.say(speaker, cheers[(_round - 1) % cheers.size()], 3.0)
	gathered.emit(guests)


func _start_eating() -> void:
	_enter(Stage.EATING)
	_bites = 0
	_forget_leavers()
	_honoured_leads = _is_present(honoured)
	for guest in _guests:
		if not _honoured_leads or guest.person == honoured:
			_serve(guest)


func _serve(guest: Guest) -> void:
	guest.plate = CakePlate.give_to(guest.person.look)
	CakeClips.play(guest.person.look, CakeClips.EAT)


## The birthday person gets a one-bite head start; then they eat together.
func _eat() -> void:
	if _guests.is_empty() or _stage_time >= CakeClips.EAT_TIME * (BITES + int(_honoured_leads)):
		_finish()
		return
	if _stage_time < CakeClips.EAT_TIME * _bites + CakeClips.BITE:
		return
	_bites += 1
	for guest in _guests:
		var person := guest.person
		if not _is_present(person) or _honoured_leads and _bites == 1 and person != honoured:
			continue
		if not is_instance_valid(guest.plate):
			guest.plate = CakePlate.give_to(person.look)
		# Whoever just laughed picks up the thread again.
		if not CakeClips.is_playing(person.look, CakeClips.EAT):
			CakeClips.play(person.look, CakeClips.EAT, 0.2, 1.0, CakeClips.BITE - 0.2)
		if not eaters.has(person):
			eaters.append(person)
	if eaters.is_empty():
		return # the birthday person just walked away
	bitten.emit(eaters)
	get_tree().call_group("cake", "on_bite", eaters)


## It is over, or there is nobody left. Everyone goes on with his day.
func _finish() -> void:
	_song.stop()
	for guest in _guests:
		_let_go(guest)
	_guests.clear()
	honoured = null
	var was_busy := stage != Stage.WAITING
	_plan_next()
	if was_busy:
		ended.emit()


func _plan_next() -> void:
	_enter(Stage.WAITING)
	_next = maxf(_next + _rng.randf_range(interval_min, interval_max), _clock + notice)


# --- Guests ---

## Too late, startled, called away or dead: he no longer takes part.
func _forget_leavers() -> void:
	for guest: Guest in _guests.duplicate():
		if not _is_present(guest.person):
			_let_go(guest)
			_guests.erase(guest)


func _let_go(guest: Guest) -> void:
	if is_instance_valid(guest.plate):
		guest.plate.queue_free()
	if _is_alive(guest.person):
		CakeClips.finish(guest.person.look, CLIPS)
		Routine.of(guest.person).dismiss()


func _is_present(person: Variant) -> bool:
	return _is_alive(person) and Routine.of(person).is_attending()


## Untyped, because he may already have been freed.
func _is_alive(person: Variant) -> bool:
	return is_instance_valid(person) and not person.health.is_dead


func _target() -> Person:
	var assignment := get_tree().get_first_node_in_group("assignment") as Assignment
	if assignment == null or assignment.dossier == null or not _is_alive(assignment.dossier.target.person):
		return null
	return assignment.dossier.target.person


# --- Helpers ---

func _enter(new_stage: Stage) -> void:
	stage = new_stage
	_stage_time = 0.0


func _toward_cake() -> Vector3:
	var spots := Spot.of_kind(get_tree(), Spot.Kind.CAKE)
	return Vector3.FORWARD if spots.is_empty() else -spots[0].global_basis.z


func _is_open(point: Vector3) -> bool:
	var map := get_viewport().find_world_3d().navigation_map
	if NavigationServer3D.map_get_regions(map).is_empty():
		return true
	var nearest := NavigationServer3D.map_get_closest_point(map, point)
	return Vector2(nearest.x - point.x, nearest.z - point.z).length() < 0.12


static func _time_text(minutes: int) -> String:
	return "%d:%02d" % [minutes / 60, minutes % 60]


func _announce(text: String) -> void:
	get_tree().call_group("office_hud", "announce", text)
