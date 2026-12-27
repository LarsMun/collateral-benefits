class_name CoffeeAccident
extends Accident
## De koffieautomaat, op twee manieren te saboteren. Een klaargezet kopje is voor
## de eerstvolgende; ontkalkte koffie is voor iedereen, tot de automaat leeg is.
## Dit ongeval is de automaat zelf en slaat nooit toe: per slachtoffer loopt er
## een CoffeeDose mee. Zet hem als kind in een CoffeeMachine, bij een COFFEE-Spot.

## Voor de ongevallenmelding. {naam} is het slachtoffer.
const REPORTS: Array[String] = [
	"{naam} is vandaag even flink leeggelopen. Fijn dat dat bij ons kan!",
	"De koffie van {naam} is als onvergetelijk beoordeeld. Er volgen geen verdere beoordelingen.",
	"{naam} is volledig kalkvrij verklaard. Wij danken {naam} voor de deelname.",
	"{naam} zat de laatste tijd niet lekker in zijn vel. Dat vel is inmiddels ruimer bemeten.",
	"Goed nieuws: {naam} heeft tijdens de pauze alle hoeken van het kantoor gezien. Dat noemen wij betrokkenheid.",
	"{naam} had last van een opgeblazen gevoel. De klacht is verholpen, {naam} ook.",
	"Herinnering: koffie drinkt u op eigen risico en op eigen vloer. Met dank aan {naam} voor de demonstratie.",
]
const SERVE_TEXTS: Array[String] = [
	"Nieuw recept! Uw mening wordt niet gevraagd.",
	"Uw koffie is bijna klaar. U ook.",
	"Extra sterk. Net als onze bedrijfscultuur.",
]
const CUP_TEXT := "Iemand heeft aan u gedacht!"
const SIP_TEXT := "Smaakt het? Antwoorden is niet nodig."
const EMPTY_TEXT := "Automaat leeg. Uw geduld wordt gewaardeerd."

const DOSE := preload("res://office/accidents/coffee/coffee_dose.tscn")
const GURGLE := preload("res://office/accidents/coffee/gurgle.wav")
const CUP_COLOR := Color(0.62, 0.22, 0.95)
const TAP_COLOR := Color(0.35, 0.95, 0.25)
const SPOT_REACH := 2.5

## Zoveel slachtoffers maakt een ontkalkte automaat.
@export var portions: int = 3
## Tijd tussen de slok en de eerste echte klachten.
@export var delay_range := Vector2(4.0, 8.0)

var spot: Spot

var _dose: CoffeeDose
## Iedereen die al iets binnen heeft; die krijgt niet nog een kopje.
var _served: Array[Person] = []
var _refused: Person
var _shake: float = 0.0
var _next_gurgle: float = 0.0
var _text: int = 0
var _can_rest: Transform3D
var _can_tween: Tween
var _machine: Node3D
var _machine_rest: Vector3

@onready var cup: Accident = $Cup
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
	CoffeeClips.library(&"men")
	CoffeeClips.library(&"women")


func arm() -> void:
	super()
	if phase == Phase.ARMED:
		_pour_can(true)


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_pour_can(false)


## Wie nu ergens rondloopt met de koffie in zijn maag.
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
		# Hersteld terwijl hij nog stond te ruiken: dan is er niets aan de hand.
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
		_say(EMPTY_TEXT, 4.0)


func _find_spot() -> Spot:
	var best: Spot = null
	for other in Spot.of_kind(get_tree(), Spot.Kind.COFFEE):
		var distance := other.global_position.distance_to(global_position)
		if distance < SPOT_REACH and (best == null or distance < best.global_position.distance_to(global_position)):
			best = other
	return best


func _find_drinker() -> Person:
	var person := spot.user()
	return person if person != null and person.look.action == CharacterLook.Action.DRINK \
			and not _served.has(person) else null


func _source_of(dose: CoffeeDose) -> Accident:
	return cup if dose.color == CUP_COLOR else self


func _serve(drinker: Person, source: Accident, color: Color) -> void:
	_dose = DOSE.instantiate()
	_dose.cause = cause
	_dose.color = color
	_dose.delay = randf_range(delay_range.x, delay_range.y)
	_dose.spot = spot
	add_child(_dose)
	_dose.swallowed.connect(_on_swallowed.bind(source))
	if source == cup:
		_say(CUP_TEXT, 3.0)
	else:
		_say(SERVE_TEXTS[_text % SERVE_TEXTS.size()], 3.0)
		_text += 1
		_shake = 1.0
	_next_gurgle = 0.0
	_dose.arm()
	_dose.trigger(drinker)


func _on_swallowed(person: Person, source: Accident) -> void:
	_served.append(person)
	if source == self:
		portions -= 1
		if portions > 0:
			_say(SIP_TEXT, 2.5)
			return
		_say(EMPTY_TEXT, 6.0)
		Sfx.play(self, &"denied", global_position + Vector3.UP * 1.4, -8.0)
	source._set_phase(Phase.DONE)


# --- Wat de speler ziet ---

func _show_state(delta: float) -> void:
	var tasting := _dose != null and _dose.is_tasting()
	var from_cup := tasting and _source_of(_dose) == cup
	# Het kopje staat klaar, tot iemand het pakt.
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


## De jerrycan gaat ondersteboven op het bonenreservoir, of terug op zijn plek.
func _pour_can(on: bool) -> void:
	var goal := Transform3D(Basis.from_euler(Vector3(0, 0.25, PI - 0.12)), Vector3(-0.1, 2.5, -0.04)) \
			if on else _can_rest
	if _can_tween:
		_can_tween.kill()
	_can_tween = create_tween()
	_can_tween.tween_property(_can, "transform", goal, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say(text: String, seconds: float) -> void:
	_popup.say(text, seconds)
	Sfx.play(self, &"hack", global_position + Vector3.UP * 1.5, -16.0)
