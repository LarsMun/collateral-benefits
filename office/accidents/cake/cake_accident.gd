class_name CakeAccident
extends Accident
## Opgewaardeerde taart. Bij de eerste hap laat iemand een boer met een
## rookwolkje, bij de tweede gaat iedereen die at om de beurt om. Zet deze scène
## als kind in een Cake. TreatBreak meldt de happen via de groep "cake".

## Voor de ongevallenmelding. {naam} is het slachtoffer.
const REPORTS: Array[String] = [
	"{naam} heeft tijdens het vreugdemoment het maximum aan vreugde bereikt. Gefeliciteerd!",
	"{naam} vond de taart om bij neer te vallen. Wij noteren een negen.",
	"De traktatie was bedoeld als afscheid van een collega. {naam} was niet die collega, maar het komt goed uit.",
	"{naam} nam een klein stukje. Volgende keer ook een klein stukje, maar dan van iets anders.",
	"Uit evaluatie blijkt dat {naam} het teamgevoel tot het einde heeft vastgehouden.",
	"{naam} is door de taart heen. Er is nog over. Wie wil?",
	"Lief team, {naam} trakteert voortaan niet meer. De lijst hangt in de kantine.",
	"De vreugdeversterker werkt naar behoren. {naam} deed dat tot 14:03 ook.",
]
const WEIRD := Color(0.45, 1.0, 0.25)
## Hoger dan schrik: wie at, rent niet meer weg.
const DOOMED_PRIORITY := 25
const WITNESS_RANGE := 7.0
const STARTLE_SECONDS := 1.4
const FIZZ := preload("res://office/accidents/cake/fizz.wav")
const BURP := preload("res://office/accidents/cake/burp.wav")

## Leeg: de ouder.
@export var cake: Node3D

var _eaters: Array[Person] = []
var _order: Array[Person] = []
var _weird: float = 0.0
var _weird_goal: float = 0.0
var _time: float = 0.0
var _layers: Node3D
var _layers_rest: Transform3D
var _candles: MeshInstance3D
var _flame_surface: int = -1
var _flame := StandardMaterial3D.new()

@onready var _light: OmniLight3D = $Light
@onready var _bubbles: CPUParticles3D = $Bubbles
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _fizz: AudioStreamPlayer3D = $Fizz
@onready var _domino: CakeDomino = $Domino


func _ready() -> void:
	add_to_group("cake")
	if cake == null:
		cake = get_parent()
	_layers = cake.get_node("Cake")
	_layers_rest = _layers.transform
	_candles = cake.get_node("Candles")
	for i in _candles.mesh.get_surface_count():
		if (_candles.mesh.surface_get_material(i) as BaseMaterial3D).emission_enabled:
			_flame_surface = i
	_flame.emission_enabled = true


## TreatBreak: deze mensen hebben tot nu toe een hap genomen.
func on_bite(eaters: Array[Person]) -> void:
	if phase != Phase.ARMED:
		return
	_eaters = eaters.duplicate()
	var living := _living_eaters()
	if not living.is_empty():
		trigger(living[0])


func arm() -> void:
	super()
	_weird_goal = 0.35


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_weird_goal = 0.0


func _process(delta: float) -> void:
	if phase == Phase.STRIKE or phase == Phase.DONE:
		return
	_time += delta
	_weird = move_toward(_weird, _weird_goal, delta * 1.2)
	_bubbles.emitting = _weird > 0.05
	_sparks.emitting = _weird > 0.6
	_bubbles.speed_scale = 0.7 + _weird
	_light.visible = _weird > 0.0
	_light.light_energy = _weird * _weird * randf_range(1.0, 1.7)
	if _weird > 0.05 and not _fizz.playing:
		_fizz.play()
	elif _weird <= 0.05 and _fizz.playing:
		_fizz.stop()
	_fizz.volume_db = lerpf(-22.0, 0.0, _weird)
	# De bovenkant bubbelt mee en de vlammen worden langer.
	var swell := _weird * 0.07
	_layers.transform = _layers_rest.scaled_local(Vector3(1.0 + swell * sin(_time * 9.0),
			1.0 + swell * sin(_time * 13.0 + 1.0), 1.0 - swell * sin(_time * 9.0)))
	_candles.set_surface_override_material(_flame_surface, _flame if _weird > 0.0 else null)
	_flame.albedo_color = Color(1, 0.85, 0.6).lerp(WEIRD, minf(_weird * 2.0, 1.0))
	_flame.emission = _flame.albedo_color
	_flame.emission_energy_multiplier = randf_range(1.6, 2.2) + _weird * 3.0
	_candles.scale.y = 1.0 + _weird * randf_range(0.5, 1.1)


# --- Verloop ---

func _on_buildup(_victim: Node3D) -> void:
	_weird_goal = 1.0


func _on_near_miss(_victim: Node3D) -> void:
	_weird_goal = 0.35
	var guests := _living_eaters()
	var burper: Person = guests.pick_random()
	for person in guests:
		if Routine.of(person) == null or Routine.of(person).is_attending():
			CakeClips.play(person.look, CakeClips.BURP if person == burper else CakeClips.LAUGH, 0.15)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(CakeClips.BURP_AT)
	tween.tween_callback(func() -> void:
		if not _is_alive(burper) or not CakeClips.is_playing(burper.look, CakeClips.BURP):
			return
		var mouth := burper.look.global_position + Vector3.UP * 1.55 - burper.global_basis.z * 0.25
		_domino.play_sound(BURP, mouth, 4.0)
		_puff(mouth, -burper.global_basis.z)
		Speech.say(burper, "Pardon.", 1.8))
	tween.tween_interval(0.5)
	tween.tween_callback(func() -> void:
		for person in guests:
			if _is_alive(person) and person != burper and CakeClips.is_playing(person.look, CakeClips.LAUGH):
				Speech.say(person, "Ha. Ha. Ha.", 1.6)
				return)


func _find_victims(_victim: Node3D) -> Array[Node3D]:
	# De rest volgt om de beurt, zie CakeDomino.
	_order = _domino_order(_living_eaters())
	return [_order[0]]


func _on_strike(_victims: Array[Node3D]) -> void:
	_fizz.stop()
	_bubbles.emitting = false
	_sparks.emitting = false
	create_tween().tween_property(_light, "light_energy", 0.0, 4.0)
	cake.add_to_group("broken")
	for person in _order:
		person.take_control(self, DOOMED_PRIORITY)
	_startle_others()
	_domino.start(_order, cake, cause)


## Langs de kring, en degene recht voor de taart als laatste.
func _domino_order(guests: Array[Person]) -> Array[Person]:
	var middle := cake.global_position
	var last := guests[0]
	for person in guests:
		if _flat(person.global_position - middle - _front() * 1.5) < _flat(last.global_position - middle - _front() * 1.5):
			last = person
	var result := guests.duplicate()
	result.erase(last)
	var side := cake.global_basis.x
	result.sort_custom(func(a: Person, b: Person) -> bool:
		return side.dot(a.global_position - middle) < side.dot(b.global_position - middle))
	result.append(last)
	return result


func _startle_others() -> void:
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person == null or person.health.is_dead or _order.has(person) \
				or _flat(person.global_position - cake.global_position) > WITNESS_RANGE \
				or OfficeRoom.at(get_tree(), person.global_position) != OfficeRoom.at(get_tree(), cake.global_position):
			continue
		if not person.take_control(self, 10):
			continue
		var offset := cake.global_position - person.global_position
		person.act(CharacterLook.Action.STARTLE)
		person.face(atan2(-offset.x, -offset.z))
		get_tree().create_timer(STARTLE_SECONDS, false, true).timeout.connect(func() -> void:
			if is_instance_valid(person):
				person.release_control(self))


# --- Hulpjes ---

func _living_eaters() -> Array[Person]:
	var result: Array[Person] = []
	for person: Variant in _eaters:
		if _is_alive(person):
			result.append(person)
	return result


## Richting van de taart naar de gasten.
func _front() -> Vector3:
	return cake.global_basis.orthonormalized().z


func _flat(offset: Vector3) -> float:
	return Vector2(offset.x, offset.z).length()


func _puff(at: Vector3, direction: Vector3) -> void:
	var smoke: CPUParticles3D = $Burp.duplicate()
	add_child(smoke)
	smoke.global_position = at
	smoke.direction = smoke.global_basis.inverse() * (direction + Vector3.UP * 0.5)
	smoke.finished.connect(smoke.queue_free)
	smoke.emitting = true
