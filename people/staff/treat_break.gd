class_name TreatBreak
extends Node
## Het traktatiemoment. De AI kondigt het aan, een paar medewerkers gaan in een
## halve kring om de taart staan, klappen, nemen een stukje en gaan weer aan het
## werk. Zet er één in het level; de plek volgt uit de Spots van het soort CAKE.
## Bij elke hap roept hij "on_bite" aan op de groep "cake", met wie er al at.

signal announced
## Iedereen die er is, staat klaar.
signal gathered(guests: Array[Person])
signal bitten(eaters: Array[Person])
signal ended

enum Stage { WAITING, ANNOUNCED, GATHERING, CHEERING, EATING, CLOSED }

const INVITATIONS: Array[String] = [
	"Er is taart in de kantine. Vreugde is van {van} tot {tot}.",
	"Er is opnieuw taart. Uw enthousiasme wordt verwacht van {van} tot {tot}.",
	"Een collega is jarig of vertrekt. Meeleven kan in de kantine van {van} tot {tot}.",
	"De kantine heeft taart. Spontaan samenkomen is van {van} tot {tot}.",
]
const CLOSED_TEXT := "Het vreugdemoment is eerder afgerond dan gepland. De resterende vreugde vervalt."
const CHEERS: Array[String] = ["Hoera. Hoera. Hoera.", "Gefeliciteerd, [naam]!", "Lang leve de afdeling!", "Wie is er eigenlijk jarig?"]

const OPENING_MINUTES := 14 * 60
const DURATION_MINUTES := 2
const RING_RADIUS := 1.65
## Verder uit elkaar staan ze niet, in graden op de kring.
const RING_STEP := 26.0
## Van de plek voor de tafel tot het midden van de taart.
const CAKE_DISTANCE := 1.25
## Wie er dan nog niet is, eet niet mee.
const GATHER_SECONDS := 45.0
const CHEER_SECONDS := 5.0
const BITES := 2
const CLIPS: Array[StringName] = [CakeClips.CLAP, CakeClips.EAT, CakeClips.BURP, CakeClips.LAUGH]

class Guest:
	## Kan tussentijds opgeruimd zijn, zie _is_alive.
	var person: Person
	var place: Vector3
	var plate: Node3D


@export var first_after: float = 120.0
## Tijd van het begin van de ene tot het begin van de volgende.
@export var interval_min: float = 210.0
@export var interval_max: float = 240.0
## Zo lang van tevoren komt de aankondiging.
@export var notice: float = 15.0
@export var guests_min: int = 4
@export var guests_max: int = 5
## 0: elke keer anders.
@export var random_seed: int = 0

var stage := Stage.WAITING
## Wie er dit moment een hap heeft genomen.
var eaters: Array[Person] = []

var _clock: float = 0.0
var _next: float
var _stage_time: float = 0.0
var _retry_left: float = 0.0
var _bites: int = 0
var _round: int = 0
var _target_missed: bool = false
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


## Geen taart meer: iedereen gaat weg en er komt geen volgende keer.
func close() -> void:
	if stage == Stage.CLOSED:
		return
	_finish()
	stage = Stage.CLOSED
	_announce(CLOSED_TEXT)


## Midden van de taart, op de vloer.
func center() -> Vector3:
	var spots := Spot.of_kind(get_tree(), Spot.Kind.CAKE)
	var middle := Vector3.ZERO
	for spot in spots:
		middle += spot.global_position / spots.size()
	return middle + _toward_cake() * CAKE_DISTANCE


## Plekken in een halve kring voor de tafel, van links naar rechts. Waar een muur
## of tafel staat, komt niemand.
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


## Wie er nu op zijn plek staat.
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


# --- Verloop ---

func _invite() -> void:
	if Spot.of_kind(get_tree(), Spot.Kind.CAKE).is_empty():
		_plan_next()
		return
	_enter(Stage.ANNOUNCED)
	var from := OPENING_MINUTES + ceili(_next / 60.0)
	var text := INVITATIONS[_round % INVITATIONS.size()]
	_announce(text.format({"van": _time_text(from), "tot": _time_text(from + DURATION_MINUTES)}))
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


## Willekeurig, maar het doelwit mist nooit twee keer achter elkaar.
func _choose_guests() -> Array[Person]:
	var pool: Array[Person] = []
	for person: Person in get_tree().get_nodes_in_group("staff"):
		# De bewaker blijft op zijn post; de klusjesman is extern en heeft geen recht op taart.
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
	elif present == _guests.size() or _stage_time >= GATHER_SECONDS:
		if present == 0:
			_finish()
			return
		_forget_leavers()
		_start_cheering()


## Wie nog niet onderweg is of onderweg is afgehaakt, krijgt een herinnering.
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
	Speech.say(guests[_rng.randi_range(0, guests.size() - 1)], CHEERS[(_round - 1) % CHEERS.size()], 3.0)
	gathered.emit(guests)


func _start_eating() -> void:
	_enter(Stage.EATING)
	_bites = 0
	_forget_leavers()
	for guest in _guests:
		guest.plate = CakePlate.give_to(guest.person.look)
		CakeClips.play(guest.person.look, CakeClips.EAT)


func _eat() -> void:
	if _guests.is_empty() or _stage_time >= CakeClips.EAT_TIME * BITES:
		_finish()
		return
	if _stage_time < CakeClips.EAT_TIME * _bites + CakeClips.BITE:
		return
	_bites += 1
	for person in attending():
		# Wie net lachte, pakt de draad weer op.
		if not CakeClips.is_playing(person.look, CakeClips.EAT):
			CakeClips.play(person.look, CakeClips.EAT, 0.2, 1.0, CakeClips.BITE - 0.2)
		if not eaters.has(person):
			eaters.append(person)
	bitten.emit(eaters)
	get_tree().call_group("cake", "on_bite", eaters)


## Het is klaar, of er is niemand meer. Iedereen gaat verder met zijn dag.
func _finish() -> void:
	_song.stop()
	for guest in _guests:
		_let_go(guest)
	_guests.clear()
	var was_busy := stage != Stage.WAITING
	_plan_next()
	if was_busy:
		ended.emit()


func _plan_next() -> void:
	_enter(Stage.WAITING)
	_next = maxf(_next + _rng.randf_range(interval_min, interval_max), _clock + notice)


# --- Gasten ---

## Te laat, geschrokken, weggeroepen of dood: die doet niet meer mee.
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


## Zonder type, want hij kan al opgeruimd zijn.
func _is_alive(person: Variant) -> bool:
	return is_instance_valid(person) and not person.health.is_dead


func _target() -> Person:
	var assignment := get_tree().get_first_node_in_group("assignment") as Assignment
	if assignment == null or assignment.dossier == null or not _is_alive(assignment.dossier.target.person):
		return null
	return assignment.dossier.target.person


# --- Hulpjes ---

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
