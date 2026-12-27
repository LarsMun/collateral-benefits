class_name ChairLaunch
extends Node3D
## Wat er na de klap te zien is: omhoog op de zitting, tegen het plafond, achterover
## terug naar beneden. De gasveer gaat door het plafond en komt later terug.

## De choreografie is klaar; het lichaam blijft liggen.
signal finished

const RISE_TIME := 0.24
const HANG_TIME := 0.5
const FALL_TIME := 0.56
const SETTLE_TIME := 0.26
const SPRING_DELAY := 1.0
const SPRING_FALL := 0.4
## Losgeschoten is de veer groter, anders zie je hem op speelafstand niet.
const SPRING_SIZE := 1.7
## Afstand van de heupen tot de kruin, zittend.
const SITTING_HEIGHT := 0.82
## De houding DEAD ligt zoveel verder naar achteren dan het einde van SLIP.
const DEAD_SHIFT := 0.62
const HIT_RADIUS := 0.8

enum Step { NONE, RISE, HANG, FALL, SETTLE, WAIT, SPRING, DONE }

var _step := Step.NONE
var _time: float = 0.0
var _person: Person
var _gesture: SeatedGesture
var _seat: Node3D
var _spring: Node3D
var _landing: Vector3
var _ceiling: float
var _cause: StringName
var _hits_others: bool
var _floor: float
var _start: Transform3D
var _seat_offset: Transform3D
var _seat_from: Transform3D
var _seat_rest: Transform3D
var _seat_landed: bool = false
var _hips_from: Vector3
var _yaw_from: float
var _yaw_to: float
var _target: Vector3

@onready var _blood: CPUParticles3D = $Blood
@onready var _dust: CPUParticles3D = $Dust
@onready var _flakes: CPUParticles3D = $Flakes
@onready var _jet: CPUParticles3D = $Jet
@onready var _twang: AudioStreamPlayer3D = $Twang


func start(person: Person, gesture: SeatedGesture, chair: Node3D, landing: Vector3,
		ceiling_height: float, cause: StringName, hits_others: bool) -> void:
	# Los van stoel en ongeval, zodat alles blijft liggen waar het valt.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_person = person
	_gesture = gesture
	_seat = chair.get_node("Seat")
	_spring = chair.get_node("GasSpring")
	_landing = landing
	_floor = landing.y
	_ceiling = _floor + ceiling_height
	_cause = cause
	_hits_others = hits_others
	_start = person.global_transform.orthonormalized()
	_seat_rest = _seat.global_transform
	_seat_offset = _start.affine_inverse() * _seat_rest
	for part: Node3D in [_seat, _spring]:
		var place := part.global_transform
		part.top_level = true
		part.global_transform = place
	if _gesture:
		_gesture.notice = 0.0
		_gesture.shrug = 0.0
		_gesture.flail = 1.0
	# Pas na de klap, want doodgaan zet zelf een houding.
	_person.look.play.call_deferred(CharacterLook.Action.SIT)

	_twang.global_position = _start.origin
	_twang.play()
	Sfx.play(self, &"impact", _start.origin, 2.0)
	_burst(_blood, _start.origin + Vector3.UP * 0.5, 0.6)
	Gore.pool(self, _start.origin, 0.2, 9)
	_shake(0.12)
	get_tree().call_group("camera_rig", "watch", _start.origin.lerp(_landing, 0.6), 3.0)
	_jet.emitting = true
	_enter(Step.RISE)


func _physics_process(delta: float) -> void:
	if _step == Step.NONE or _step == Step.DONE or not is_instance_valid(_person):
		return
	_time += delta
	match _step:
		Step.RISE:
			_rise()
		Step.HANG:
			_hang()
		Step.FALL:
			_fall()
		Step.SETTLE:
			_settle()
		Step.WAIT:
			if _time >= SPRING_DELAY:
				_enter(Step.SPRING)
		Step.SPRING:
			_drop_spring()
	if _step >= Step.HANG and _step < Step.SPRING:
		_fly_spring(delta)
	if _step >= Step.FALL and not _seat_landed:
		_drop_seat()


func _rise() -> void:
	var progress := minf(_time / RISE_TIME, 1.0)
	_place_seated(lerpf(0.0, _top(), progress), 0.12 * sin(progress * 14.0))
	_spring.global_transform = Transform3D(
			_start.basis.scaled(Vector3.ONE * SPRING_SIZE), _seat.global_position + Vector3.DOWN * 0.3)
	_jet.global_position = _spring.global_position
	if progress < 1.0:
		return
	Sfx.play(self, &"slam", _person.global_position, 2.0)
	Sfx.play(self, &"squish", _person.global_position, -4.0)
	var hit := Vector3(_start.origin.x, _ceiling, _start.origin.z)
	_burst(_dust, hit)
	_burst(_flakes, hit)
	_burst(_blood, hit + Vector3.DOWN * 0.1, 0.35)
	_shake(0.22)
	_jet.emitting = false
	_enter(Step.HANG)


## Hoofd in het plafond, benen nog druk.
func _hang() -> void:
	var press := 0.09 * exp(-_time * 9.0) * cos(_time * 40.0)
	_place_seated(_top() + press, 0.05 * sin(_time * 22.0))
	if _time < HANG_TIME:
		return
	_seat_from = _seat.global_transform
	_hips_from = _hips()
	_yaw_from = _start.basis.get_euler().y
	var direction := _landing - _start.origin
	_yaw_to = atan2(direction.x, direction.z) if direction.length() > 0.3 else _yaw_from
	if _gesture:
		_gesture.queue_free()
	_person.look.play(CharacterLook.Action.SLIP, 1.25)
	Sfx.play(self, &"scream", _person.global_position, -8.0, 1.15)
	_enter(Step.FALL)


## Een hele achterwaartse salto, om de heupen.
func _fall() -> void:
	var progress := minf(_time / FALL_TIME, 1.0)
	var basis_now := Basis.from_euler(Vector3(TAU * smoothstep(0.0, 0.95, progress),
			lerp_angle(_yaw_from, _yaw_to, progress), 0.0))
	var hips := _hips_from.lerp(_landing, progress)
	hips.y = lerpf(_hips_from.y, _floor + 0.1, progress * progress)
	_person.global_transform = Transform3D(basis_now, hips - basis_now * (_person.to_local(_hips())))
	if progress < 1.0:
		return
	_person.global_transform = Transform3D(Basis(Vector3.UP, _yaw_to), _landing)
	_target = _landing - _person.global_basis.z * DEAD_SHIFT
	_person.look.play(CharacterLook.Action.DEAD)
	Sfx.play(self, &"impact", _landing, 3.0)
	Sfx.play(self, &"squish", _landing, 2.0)
	_burst(_blood, _landing + Vector3.UP * 0.2)
	Gore.pool(self, _landing + _person.global_basis.z * 0.45, 0.55, 18)
	_shake(0.3)
	_hit_others()
	_enter(Step.SETTLE)


func _settle() -> void:
	var progress := minf(_time / SETTLE_TIME, 1.0)
	var place := _landing.lerp(_target, minf(_time / CharacterLook.BLEND, 1.0))
	place.y = _floor + 0.16 * sin(PI * progress)
	_person.global_position = place
	if progress >= 1.0:
		_person.global_position = _target
		_enter(Step.WAIT)


func _fly_spring(delta: float) -> void:
	_spring.global_position += Vector3.UP * 15.0 * delta
	_spring.rotate_x(9.0 * delta)
	if _spring.global_position.y > _ceiling + 5.0:
		_spring.visible = false


## De gasveer komt terug en blijft rechtop staan waar hij terechtkomt.
func _drop_spring() -> void:
	var progress := minf(_time / SPRING_FALL, 1.0)
	var chest := _person.look.bone_position("Chest")
	var foot := Vector3(chest.x, _floor + 0.15, chest.z)
	_spring.visible = true
	_spring.global_transform = Transform3D(
			Basis.from_euler(Vector3(deg_to_rad(14.0) - (1.0 - progress) * 9.0, _yaw_to, deg_to_rad(8.0))).scaled(Vector3.ONE * SPRING_SIZE),
			foot + Vector3.UP * 6.0 * (1.0 - progress))
	if progress < 1.0:
		return
	_spring.reset_physics_interpolation()
	Sfx.play(self, &"clang", foot, 2.0, 1.3)
	Sfx.play(self, &"squish", foot)
	_burst(_blood, foot + Vector3.UP * 0.1, 0.5)
	_burst(_dust, Vector3(foot.x, _ceiling, foot.z))
	_shake(0.1)
	var jolt := _person.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	jolt.tween_property(_person, "global_position:y", _floor + 0.07, 0.06)
	jolt.tween_property(_person, "global_position:y", _floor, 0.1)
	_enter(Step.DONE)
	finished.emit()


## De zitting valt scheef terug op het onderstel.
func _drop_seat() -> void:
	const DELAY := 0.25
	const LENGTH := 0.62
	var since := _time
	if _step == Step.SETTLE:
		since += FALL_TIME
	elif _step == Step.WAIT:
		since += FALL_TIME + SETTLE_TIME
	var progress := clampf((since - DELAY) / LENGTH, 0.0, 1.0)
	var rest := _seat_rest.translated(Vector3.DOWN * 0.2)
	rest.basis = rest.basis * Basis.from_euler(Vector3(deg_to_rad(9), deg_to_rad(65), deg_to_rad(-13)))
	var place := _seat_from.origin.lerp(rest.origin, progress * progress)
	var turn := rest.basis * Basis.from_euler(Vector3(0.0, 9.0, 5.0) * (1.0 - progress))
	_seat.global_transform = Transform3D(turn, place)
	if progress >= 1.0:
		_seat_landed = true
		Sfx.play(self, &"clang", place, 0.0, 0.8)
		var wobble := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		wobble.tween_method(func(left: float) -> void:
			_seat.global_basis = Basis(Vector3.RIGHT, 0.25 * left * sin(left * 25.0)) * rest.basis,
			1.0, 0.0, 0.7)


# --- Gevolgen op de landingsplek ---

func _hit_others() -> void:
	for node in get_tree().get_nodes_in_group("people"):
		var other := node as Person
		if not _hits_others or other == null or other == _person or other.health.is_dead:
			continue
		if other.global_position.distance_to(_landing) <= HIT_RADIUS:
			_burst(_blood, other.global_position + Vector3.UP)
			Gore.pool(self, other.global_position, 0.45)
			other.health.take_damage(INF, _cause)
	for node in get_tree().get_nodes_in_group("reactive"):
		var spill := node as Spill
		if spill and spill.has_trait(Traits.Type.POWERED) \
				and spill.global_position.distance_to(_landing) <= spill.radius + HIT_RADIUS:
			_sizzle()
			return


## In een plas onder stroom: nog even stuiptrekken.
func _sizzle() -> void:
	for i in 7:
		await get_tree().create_timer(0.11, false, true).timeout
		if not is_instance_valid(_person):
			return
		Flash.burst(self, _landing + Vector3.UP * 0.5, Color(0.5, 0.8, 1.0), 5.0, 4.0)
		_person.look.position = Vector3(randf_range(-0.05, 0.05), 0.09 * (i % 2), 0.0)
		_person.look.rotation.y = randf_range(-0.12, 0.12)
		if i % 3 == 0:
			Sfx.play(self, &"hack", _landing, -2.0, 1.6)
	_person.look.transform = Transform3D.IDENTITY


# --- Hulpjes ---

func _enter(step: Step) -> void:
	_step = step
	_time = 0.0


## Hoogte van de oorsprong als zijn kruin het plafond raakt.
func _top() -> float:
	return _ceiling - _floor - 0.565 - SITTING_HEIGHT


func _place_seated(height: float, sway: float) -> void:
	var place := _start.translated(Vector3.UP * height)
	place.basis = place.basis * Basis(Vector3.BACK, sway)
	_person.global_transform = place
	_seat.global_transform = place * _seat_offset


func _hips() -> Vector3:
	return _person.look.bone_position("Hips")


func _shake(amount: float) -> void:
	get_tree().call_group("camera_rig", "shake", amount)


## Laat een kopie van een deeltjesbron één keer afgaan.
func _burst(source: CPUParticles3D, at: Vector3, amount: float = 1.0) -> void:
	var copy: CPUParticles3D = source.duplicate()
	copy.amount = maxi(roundi(source.amount * amount), 1)
	copy.position = at
	copy.finished.connect(copy.queue_free)
	add_child(copy)
	copy.emitting = true
