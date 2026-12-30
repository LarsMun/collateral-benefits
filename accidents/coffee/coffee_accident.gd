class_name CoffeeAccident
extends Accident
## The coffee machine, which can be sabotaged in two ways. A cup set out is for
## the next one; descaled coffee is for everyone, until the machine is empty.
## This accident is the machine itself and never strikes: a CoffeeDose goes along
## with each victim. Put it as a child of a CoffeeMachine, near a COFFEE Spot.
## A cup set out can also be taken to someone's desk, see DeskCup.

const DOSE := preload("res://accidents/coffee/coffee_dose.tscn")
const GURGLE := preload("res://accidents/coffee/gurgle.wav")
const CUP_COLOR := Color(0.62, 0.22, 0.95)
const TAP_COLOR := Color(0.35, 0.95, 0.25)
const SPOT_REACH := 2.5

## This many victims does a descaled machine make.
@export var portions: int = 3
## Time between the sip and the first real complaints.
@export var delay_range := Vector2(4.0, 8.0)

var spot: Spot
## Is the lid of the reservoir open? See CoffeeFault.
var is_flap_open: bool = false

var _dose: CoffeeDose
## Everyone who already has something inside; they do not get another cup.
var _served: Array[Person] = []
var _refused: Person
var _shake: float = 0.0
var _next_gurgle: float = 0.0
var _text: int = 0
var _can_rest: Transform3D
var _can_tween: Tween
var _machine: Node3D
var _machine_rest: Vector3
var _flap := Node3D.new()

@onready var cup: Accident = $Cup
@onready var _cup_sabotage: Sabotage = $CupSabotage
@onready var _can: Node3D = $Can
@onready var _gift: Node3D = $Gift
@onready var _popup: AiPopup = $Popup
@onready var _tap_vapor: CPUParticles3D = $TapVapor
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	_can_rest = _can.transform
	_machine = get_parent().get_node_or_null("Machine")
	if _machine != null:
		_machine_rest = _machine.position
	_can.visible = false
	_build_flap()
	CoffeeClips.library(&"men")
	CoffeeClips.library(&"women")


func arm() -> void:
	super()
	if phase == Phase.ARMED:
		open_flap()
		_pour_can(true)


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_pour_can(false)


## Stays open afterwards. Closing it is not part of the assignment.
func open_flap() -> void:
	if is_flap_open:
		return
	is_flap_open = true
	Sfx.play(self, &"rattle", global_position + Vector3.UP * 2.0, -10.0, 1.3)
	var tween := create_tween()
	tween.tween_property(_flap, "rotation:x", -1.65, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Takes away the cup set out at the machine. A new one can come after that.
func take_cup() -> void:
	_renew_cup()
	_use_portion()


## Someone drinks a cup that is not at the machine. Returns the course.
func serve_elsewhere(drinker: Person) -> CoffeeDose:
	var dose := _make_dose(CUP_COLOR)
	dose.swallowed.connect(func(person: Person) -> void: _served.append(person))
	dose.arm()
	dose.trigger(drinker)
	return dose


func has_served(person: Person) -> bool:
	return _served.has(person)


## Who is walking around somewhere now with the coffee in his stomach.
func victims_underway() -> int:
	var count := 0
	for child in get_children():
		if child is CoffeeDose and child.is_working():
			count += 1
	return count


func _physics_process(delta: float) -> void:
	_show_state(delta)
	if spot == null:
		spot = _find_spot()
		return
	if _dose != null:
		# Repaired while he was still smelling it: then nothing is wrong.
		if _dose.is_tasting() and _source_of(_dose).phase != Phase.ARMED:
			_dose.cancel()
		if not _dose.is_tasting():
			_dose = null
		return
	var drinker := _find_drinker()
	if drinker == null:
		_refused = null
	elif cup.phase == Phase.ARMED:
		_serve(drinker, cup, CUP_COLOR)
	elif phase == Phase.ARMED:
		_serve(drinker, self, TAP_COLOR)
	elif phase == Phase.DONE and drinker != _refused:
		_refused = drinker
		_say(Texts.one("COFFEE_EMPTY"), 4.0)


func _find_spot() -> Spot:
	var best: Spot = null
	for other in Spot.of_kind(get_tree(), Spot.Kind.COFFEE):
		var distance := other.global_position.distance_to(global_position)
		if distance < SPOT_REACH and (best == null or distance < best.global_position.distance_to(global_position)):
			best = other
	return best


func _find_drinker() -> Person:
	var person := Person.using(spot)
	return person if person != null and person.look.action == CharacterLook.Action.DRINK \
			and not _served.has(person) else null


func _source_of(dose: CoffeeDose) -> Accident:
	return cup if dose.color == CUP_COLOR else self


func _serve(drinker: Person, source: Accident, color: Color) -> void:
	_dose = _make_dose(color)
	_dose.spot = spot
	_dose.swallowed.connect(_on_swallowed.bind(source))
	if source == cup:
		_say(Texts.one("COFFEE_CUP"), 3.0)
	else:
		var servings := Texts.all("COFFEE_SERVING")
		_say(servings[_text % servings.size()], 3.0)
		_text += 1
		_shake = 1.0
	_next_gurgle = 0.0
	_dose.arm()
	_dose.trigger(drinker)


func _make_dose(color: Color) -> CoffeeDose:
	var dose: CoffeeDose = DOSE.instantiate()
	dose.cause = cause
	dose.color = color
	dose.delay = randf_range(delay_range.x, delay_range.y)
	add_child(dose)
	return dose


func _on_swallowed(person: Person, source: Accident) -> void:
	_served.append(person)
	if source == cup:
		cup._set_phase(Phase.DONE)
		if phase == Phase.ARMED:
			_renew_cup()
	_use_portion()


## Every cup from a descaled machine comes off the supply.
func _use_portion() -> void:
	if phase != Phase.ARMED:
		return
	portions -= 1
	if portions > 0:
		_say(Texts.one("COFFEE_SIP"), 2.5)
		return
	_say(Texts.one("COFFEE_EMPTY"), 6.0)
	Sfx.play(self, &"denied", global_position + Vector3.UP * 1.4, -8.0)
	_set_phase(Phase.DONE)


## The previous cup is gone; a new one may stand there again.
func _renew_cup() -> void:
	cup._set_phase(Phase.IDLE)
	_cup_sabotage.is_done = false


# --- What the player sees ---

func _show_state(delta: float) -> void:
	var tasting := _dose != null and _dose.is_tasting()
	var from_cup := tasting and _source_of(_dose) == cup
	# The cup is ready, until someone takes it.
	_gift.visible = cup.phase == Phase.ARMED and not from_cup
	_tap_vapor.emitting = phase == Phase.ARMED
	_light.visible = phase == Phase.ARMED
	_light.light_energy = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.004) + _shake * 0.8
	_shake = move_toward(_shake, 0.12 if phase == Phase.ARMED else 0.0, delta * 0.35)
	if _machine != null:
		var jitter := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1))
		_machine.position = _machine_rest + jitter * 0.014 * _shake
	if phase != Phase.ARMED:
		return
	_next_gurgle -= delta
	if _next_gurgle <= 0.0:
		_next_gurgle = 1.3 if tasting else randf_range(3.0, 6.0)
		_shake = maxf(_shake, 0.45)
		$Bubbles.restart()
		CoffeeDose.play_at(self, GURGLE, global_position + Vector3.UP * 1.4, -3.0 if tasting else -12.0)


## The lid on the bean reservoir, with a dark hole under it.
func _build_flap() -> void:
	_flap.position = Vector3(-0.12, 2.137, -0.18)
	add_child(_flap)
	var lid := FurnitureBuilder.new()
	lid.box("accent_mustard", Vector3(0.32, 0.022, 0.31), Vector3(0, 0.012, 0.155), 0.006)
	lid.box("chrome", Vector3(0.1, 0.02, 0.03), Vector3(0, 0.032, 0.28), 0.005)
	lid.cylinder("chrome", 0.012, 0.24, Vector3(0.12, 0.0, 0), 0.002, 8, Vector3(0, 0, 90))
	var hole := FurnitureBuilder.new()
	hole.cylinder("server_dark", 0.15, 0.05, Vector3(-0.12, 2.083, -0.04), 0.004, 18)
	for part: Array in [[lid, _flap], [hole, self]]:
		var visual := MeshInstance3D.new()
		visual.mesh = part[0].build()
		part[1].add_child(visual)


## The jerrycan goes upside down onto the bean reservoir, or is gone again.
func _pour_can(on: bool) -> void:
	_can.visible = on
	var goal := Transform3D(Basis.from_euler(Vector3(0, 0.25, PI - 0.12)), Vector3(-0.1, 2.5, -0.04)) \
			if on else _can_rest
	if _can_tween:
		_can_tween.kill()
	_can_tween = create_tween()
	_can_tween.tween_property(_can, "transform", goal, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The machine opened its own flap because no handyman came: it says so
## itself, so that it does not look as if an employee did it.
func announce_self_service() -> void:
	Sfx.play(self, &"button", global_position + Vector3.UP * 1.5, -6.0, 0.8)
	_say(Texts.pick("COFFEE_SELF_OPENED"), 5.0)


func _say(text: String, seconds: float) -> void:
	_popup.say(text, seconds)
	Sfx.play(self, &"hack", global_position + Vector3.UP * 1.5, -16.0)
