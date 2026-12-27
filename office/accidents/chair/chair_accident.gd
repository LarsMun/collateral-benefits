class_name ChairAccident
extends Accident
## Losgedraaide gasveer. Wie gaat zitten, zakt eerst een stukje weg en wordt de
## volgende keer gelanceerd. Zet hem als kind in een Workstation.

## Voor de ongevallenmelding. {naam} is het slachtoffer.
const REPORTS: Array[String] = [
	"{naam} heeft vandaag een verticale carrièrestap gemaakt. Wij feliciteren {naam} en nemen de vacature in behandeling.",
	"De bureaustoel van {naam} is in hoogte verstelbaar gebleken. Het maximum stond niet in de handleiding en is nu bekend.",
	"{naam} heeft het plafond bereikt binnen de huidige functie. Letterlijk. De plafondplaat wordt verrekend met het laatste salaris.",
	"Goed nieuws: {naam} zat 0 minuten te lang. Vergeet niet zelf ook regelmatig even op te staan!",
	"Ergonomisch incident bij {naam}. De stoel is getest door een onafhankelijke partij, namelijk {naam}. Oordeel: onvoldoende.",
	"{naam} is kortstondig boven zichzelf uitgestegen. Wij zoeken een collega die met beide benen op de grond staat.",
]
const SIT_DISTANCE := 0.5
const NEAR_MISS_SAG := 0.16
## Iemand die blijft zitten, is na zoveel seconden alsnog aan de beurt.
const PATIENCE := Vector2(6.0, 10.0)

## Leeg: de Chair van de ouder.
@export var chair: Node3D
@export var ceiling_height: float = 3.0
## Raakt het lichaam ook een collega die op de landingsplek staat?
@export var can_hit_bystander: bool = true

var _sitter: Person
var _patience_left: float = 0.0
## Hoever de zitting is gezakt, in meters.
var _sag: float = 0.0
var _tremble: float = 0.0
var _motion: Tween
var _gesture: SeatedGesture
var _seat_rest: Transform3D
var _spring_rest: Transform3D

@onready var _seat_area: Area3D = $SeatArea
@onready var _hiss: AudioStreamPlayer3D = $Hiss
@onready var _sigh: AudioStreamPlayer3D = $Sigh
@onready var _leak: CPUParticles3D = $Leak
var _seat: Node3D
var _spring: Node3D


func _ready() -> void:
	if chair == null:
		chair = get_parent().get_node("Chair")
	_seat = chair.get_node("Seat")
	_spring = chair.get_node("GasSpring")
	_seat_rest = _seat.transform
	_spring_rest = _spring.transform


func arm() -> void:
	super()
	if phase == Phase.ARMED:
		# Wie er al zat, merkt het pas na een tijdje.
		_sitter = _find_sitter()
		_reset_patience()


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_recover()


## Waar het midden van het lichaam terechtkomt, vlak op de vloer. De eerste vrije
## plek, het liefst recht achter de stoel.
func landing_point() -> Vector3:
	var forward := chair.global_basis.orthonormalized()
	for distance: float in [1.25, 0.95]:
		for degrees: float in [0, 35, -35, 70, -70, 105, -105]:
			var direction := forward * Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
			if _has_room(direction, distance):
				return chair.global_position + direction * distance
	# Nergens plek: met de benen onder het bureau, dan blijft het hoofd uit de muur.
	return chair.global_position + forward * Vector3.FORWARD * 0.25


func _physics_process(delta: float) -> void:
	if phase == Phase.STRIKE or phase == Phase.DONE:
		return
	# De stoel wordt verschoven als iemand gaat zitten.
	global_position = chair.global_position
	_pose_chair()
	if phase != Phase.ARMED:
		return
	var sitter := _find_sitter()
	if sitter == null:
		if _sitter != null or _sag > 0.0 and _motion == null:
			_recover()
	elif sitter != _sitter:
		_release_sitter()
		_sitter = sitter
		_reset_patience()
		trigger(sitter)
	else:
		_patience_left -= delta
		if _patience_left <= 0.0:
			_reset_patience()
			trigger(sitter)


# --- Opbouw ---

func _on_buildup(victim: Node3D) -> void:
	_sitter = victim as Person
	var last := _near_misses_left == 0
	_hiss.pitch_scale = 1.25 if last else 1.0
	_hiss.play()
	_leak.emitting = true
	var gesture := _gesture_of(_sitter)
	_start_motion()
	var step := buildup_time / 4.0
	for i in 3:
		_motion.tween_property(self, "_sag", _sag + 0.022 * (i + 1), 0.07)
		if i == 0:
			_motion.parallel().tween_property(self, "_tremble", 1.0 if last else 0.35, buildup_time * 0.8)
			if gesture:
				_motion.parallel().tween_property(gesture, "notice", 1.0, 0.25).set_delay(0.2)
		else:
			_motion.tween_interval(step - 0.07)


func _on_near_miss(_victim: Node3D) -> void:
	_leak.emitting = false
	_tremble = 0.0
	_sigh.play()
	var gesture := _gesture_of(_sitter)
	_start_motion()
	_motion.tween_property(self, "_sag", NEAR_MISS_SAG, 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if gesture:
		_motion.tween_interval(0.35)
		_motion.tween_property(gesture, "notice", 0.0, 0.2)
		_motion.tween_property(gesture, "shrug", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion.tween_interval(0.7)
		_motion.tween_property(gesture, "shrug", 0.0, 0.3)


func _on_strike(victims: Array[Node3D]) -> void:
	_stop_motion()
	_leak.emitting = false
	_hiss.stop()
	if victims.is_empty():
		return
	var victim: Person = victims[0]
	victim.take_control(self, 10)
	victim.look.transform = Transform3D.IDENTITY
	_seat.transform = _seat_rest
	_spring.transform = _spring_rest
	chair.add_to_group("broken")
	var launch: ChairLaunch = $Launch
	launch.start(victim, _gesture_of(victim), chair, landing_point(), ceiling_height, cause, can_hit_bystander)


func _in_reach(victim: Node3D) -> bool:
	return _is_sitting(victim)


# --- Intern ---

func _find_sitter() -> Person:
	for node in get_tree().get_nodes_in_group("staff"):
		if _is_sitting(node):
			return node
	for body in _seat_area.get_overlapping_bodies():
		if _is_sitting(body):
			return body
	return null


func _is_sitting(node: Node) -> bool:
	var person := node as Person
	if person == null or not person.is_seated or person.health.is_dead:
		return false
	var offset := person.global_position - chair.global_position
	return Vector2(offset.x, offset.z).length() < SIT_DISTANCE and absf(offset.y) < 1.0


func _reset_patience() -> void:
	_patience_left = randf_range(PATIENCE.x, PATIENCE.y)


## Zitting en veer zakken samen; wie erop zit, zakt en leunt mee. Alleen het
## uiterlijk beweegt, zodat de persoon zelf gewoon weg kan lopen.
func _pose_chair() -> void:
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012 * _tremble
	var tilt := Basis(Vector3.RIGHT, _sag * 1.1)
	_seat.transform = Transform3D(tilt, jitter + Vector3.DOWN * _sag) * _seat_rest
	_seat.position = _seat_rest.origin + jitter + Vector3.DOWN * _sag
	_spring.transform = _spring_rest.scaled_local(Vector3(1.0, 1.0 - _sag / 0.262, 1.0))
	if is_instance_valid(_sitter) and _is_sitting(_sitter):
		# Draai om de zitting, zodat de voeten niet door de vloer zakken.
		var hips := Vector3.UP * 0.48
		_sitter.look.transform = Transform3D(tilt, hips + jitter + Vector3.DOWN * _sag - tilt * hips)


func _recover() -> void:
	_release_sitter()
	_leak.emitting = false
	_hiss.stop()
	_tremble = 0.0
	if _sag > 0.0:
		_start_motion()
		_motion.tween_property(self, "_sag", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	else:
		_stop_motion()


func _release_sitter() -> void:
	if is_instance_valid(_sitter):
		_sitter.look.transform = Transform3D.IDENTITY
	if is_instance_valid(_gesture):
		_gesture.queue_free()
	_gesture = null
	_sitter = null


func _gesture_of(person: Person) -> SeatedGesture:
	if not is_instance_valid(_gesture):
		_gesture = SeatedGesture.attach_to(person.look)
	return _gesture


func _start_motion() -> void:
	_stop_motion()
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.finished.connect(func() -> void: _motion = null)


func _stop_motion() -> void:
	if _motion:
		_motion.kill()
	_motion = null


## Past er een liggend lichaam, en zit er geen muur of meubel tussen?
func _has_room(direction: Vector3, distance: float) -> bool:
	var space := get_world_3d().direct_space_state
	var from := chair.global_position + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * (distance + 1.0), 5)
	if not space.intersect_ray(ray).is_empty():
		return false
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.5, 1.9)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 5 # muren en meubels
	query.transform = Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)),
			from + direction * distance)
	return space.intersect_shape(query, 1).is_empty()
