class_name BalloonFlight
extends Node3D
## The finale: floating for a moment, then sputtering along the walls like a released balloon,
## landing empty and flat on the floor, and gurgling one last time.

## The choreography is done; the body stays where it lies.
signal finished

enum Step { NONE, HOVER, FLY, DROP, REST, FOUNTAIN, DONE }

const BALLOON := preload("res://accidents/coffee/balloon.wav")
const BURP := preload("res://accidents/coffee/burp.wav")
const HOVER_TIME := 0.45
const FLY_TIME := 2.4
const DROP_TIME := 0.26
const REST_TIME := 1.0
const FOUNTAIN_TIME := 1.1
## He gets no further than this from where he took off; the camera watches there.
const LEASH := 2.5
const TURNS := 7
## Height of his belly above his feet.
const BELLY := 1.1
const BODY_RADIUS := 0.45
const WALLS := 1
const SOLID := 5 # walls and furniture
const FLAT := Vector3(1.25, 0.4, 1.12)

var spill: Spill

var _step := Step.NONE
var _time: float = 0.0
var _person: Person
var _look: BloatedLook
var _points: Array[Vector3] = []
## At a point against the wall: the direction away from the wall. Otherwise zero.
var _normals: Array[Vector3] = []
var _passed: int = 0
var _floor: float
var _landing: Vector3
var _yaw: float
var _basis: Basis
var _drop_from: Transform3D
var _next_drip: float = 0.0

@onready var _jet: CPUParticles3D = $Jet
@onready var _mist: CPUParticles3D = $Mist


func start(person: Person, look: BloatedLook) -> void:
	# Separate from everything, so stains and puddle stay where they are.
	top_level = true
	global_transform = Transform3D.IDENTITY
	_person = person
	_look = look
	_floor = person.global_position.y
	_basis = person.global_basis.orthonormalized()
	_plan()
	# Only after the blow, because dying sets a pose itself.
	CoffeeClips.play.call_deferred(person.look, CoffeeClips.FLOAT, 0.08)
	Speech.say(person, Texts.one("COFFEE_HICCUP_1"), 0.5)
	CoffeeDose.play_at(self, CoffeeDose.HICCUP, person.global_position + Vector3.UP * 1.6, 2.0, 1.3)
	_enter(Step.HOVER)


func is_done() -> bool:
	return _step == Step.DONE


func landing() -> Vector3:
	return _landing


func _physics_process(delta: float) -> void:
	if _step == Step.NONE or _step == Step.DONE or not is_instance_valid(_person):
		return
	_time += delta
	match _step:
		Step.HOVER:
			_hover()
		Step.FLY:
			_fly(delta)
		Step.DROP:
			_drop()
		Step.REST:
			_rest()
		Step.FOUNTAIN:
			_spout()


# --- Route ---

## Finds a landing spot and bounces there via the walls. From every point
## the landing spot is visible, so he never ends up in the room next door.
func _plan() -> void:
	var from := _person.global_position + Vector3.UP * BELLY
	_find_landing(from)
	var above := _landing + Vector3.UP * 1.3
	_points = [from, from + Vector3.UP * 0.45]
	_normals = [Vector3.ZERO, Vector3.ZERO]
	var angle := randf() * TAU
	for i in TURNS:
		angle += randf_range(1.7, 2.7) # mostly back each time
		var height := _floor + (2.25 if i % 2 == 0 else 1.25) + randf_range(-0.15, 0.15)
		for attempt in 5:
			var target := from + Vector3.FORWARD.rotated(Vector3.UP, angle) * LEASH
			target.y = height
			var hit := _cast(_points[-1], target, WALLS)
			var normal := Vector3.ZERO
			if not hit.is_empty():
				normal = Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
				target = hit.position + hit.normal * BODY_RADIUS
			else:
				target = target.lerp(_points[-1], randf_range(0.0, 0.3))
			if target.distance_to(_points[-1]) > 0.7 and _cast(target, above, WALLS).is_empty() and _has_floor(target):
				_points.append(target)
				_normals.append(normal)
				break
			angle += 1.1
	_points.append(above)
	_normals.append(Vector3.ZERO)


func _find_landing(from: Vector3) -> void:
	var first := randf() * TAU
	for distance: float in [1.7, 1.2, 0.7]:
		for i in 10:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, first + i * TAU / 10.0)
			var place := _person.global_position + direction * distance
			for turn in 4:
				if _has_room(place, first + turn * PI / 4.0) and _has_floor(place) \
						and _cast(from, place + Vector3.UP * 1.3, WALLS).is_empty():
					_landing = place
					_yaw = first + turn * PI / 4.0
					return
	# No room anywhere: just where he stood.
	_landing = _person.global_position
	_yaw = _person.global_rotation.y


func _has_room(place: Vector3, yaw: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.5, 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = SOLID
	query.transform = Transform3D(Basis(Vector3.UP, yaw), place + Vector3.UP * 0.4)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _has_floor(place: Vector3) -> bool:
	var above := Vector3(place.x, _floor + 0.3, place.z)
	return not _cast(above, above + Vector3.DOWN * 0.7, SOLID).is_empty()


func _cast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


# --- Course ---

## For one second nothing happens, except that he leaves the floor.
func _hover() -> void:
	var progress := minf(_time / HOVER_TIME, 1.0)
	_look.amount = 1.0 + 0.12 * progress + 0.03 * sin(_time * 50.0)
	_basis = _basis.rotated(Vector3.UP, 0.02)
	_place(_points[0].lerp(_points[1], smoothstep(0.0, 1.0, progress)))
	if progress < 1.0:
		return
	CoffeeDose.play_at(self, BALLOON, _person.global_position, 4.0)
	Sfx.play(self, &"shot", _person.global_position, -10.0, 0.6)
	_splash(_look.mouth().origin, 1.0)
	get_tree().call_group("camera_rig", "shake", 0.2)
	_jet.emitting = true
	_mist.emitting = true
	_passed = 1
	_drop_cup()
	_enter(Step.FLY)


func _fly(delta: float) -> void:
	var progress := minf(_time / FLY_TIME, 1.0)
	var along := 1.0 + progress * (_points.size() - 2)
	var index := mini(int(along), _points.size() - 2)
	var weight := along - index
	if index > _passed:
		_passed = index
		_bounce(index)
	var before := _points[maxi(index - 1, 0)]
	var after := _points[mini(index + 2, _points.size() - 1)]
	var at := _points[index].cubic_interpolate(_points[index + 1], before, after, weight)
	var ahead := _points[index].cubic_interpolate(_points[index + 1], before, after, minf(weight + 0.05, 1.0))
	at += Vector3(sin(_time * 31.0), cos(_time * 37.0), cos(_time * 29.0)) * 0.06
	at = _off_the_wall(at)

	# The mouth is the spout: the head points away from where he is going.
	var direction := (at - ahead).normalized() if ahead.distance_to(at) > 0.001 else _basis.y
	var turn := Quaternion(_basis.y, direction)
	_basis = (Basis(Quaternion.IDENTITY.slerp(turn, 1.0 - exp(-9.0 * delta))) * _basis).orthonormalized()
	_basis = _basis.rotated(_basis.y.normalized(), 7.0 * delta)
	_look.amount = lerpf(1.1, 0.1, progress) * (1.0 + 0.16 * sin(_time * 60.0))
	_look.tint = lerpf(1.0, 0.35, progress)
	_place(at)
	_aim_jet(1.0 - 0.6 * progress)

	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = 0.13
		var spot := Vector3(at.x, _floor, at.z) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
		if _has_floor(spot):
			Gore.pool(self, spot, randf_range(0.05, 0.13), 2, Gore.COFFEE)
	if progress < 1.0:
		return
	_jet.emitting = false
	_mist.emitting = false
	_drop_from = _person.global_transform
	_enter(Step.DROP)


## A curve must not go through the wall.
func _off_the_wall(at: Vector3) -> Vector3:
	var center := _points[-1]
	var hit := _cast(center, at + (at - center).normalized() * BODY_RADIUS, WALLS)
	if hit.is_empty():
		return at
	var depth: float = (at - hit.position).dot(hit.normal)
	return at + hit.normal * maxf(BODY_RADIUS - 0.1 - depth, 0.0)


## The air is out. He falls, not quite right away.
func _drop() -> void:
	var progress := minf(_time / DROP_TIME, 1.0)
	var goal := Transform3D(Basis(Vector3.UP, _yaw), _landing)
	# Flat on his back in the air, with his belly above the landing spot.
	var lying := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, PI / 2.0)
	# The belly falls in a straight line and the body turns around it, like _place, so the
	# belly never swings out of the route that was checked against the walls.
	var weight := progress * progress
	var start := _drop_from.basis.orthonormalized()
	var belly_from := _drop_from.origin + start * Vector3(0, BELLY, 0)
	var belly := belly_from.lerp(goal.origin + Vector3.UP * 0.15, weight)
	_basis = Basis(start.get_rotation_quaternion().slerp(lying.get_rotation_quaternion(), weight))
	_place(belly)
	_look.amount = lerpf(0.1, -0.2, progress)
	if progress < 1.0:
		return
	_land()
	_enter(Step.REST)


func _land() -> void:
	var player := CoffeeClips.player_of(_person.look)
	player.speed_scale = 1.0
	player.play(&"dead")
	player.seek(player.current_animation_length - 0.02, true)
	_person.global_transform = Transform3D(Basis(Vector3.UP, _yaw), _landing)
	var offset := _person.look.bone_position("Torso") - _landing
	_person.global_position = _landing - Vector3(offset.x, 0.0, offset.z)
	_person.reset_physics_interpolation()
	_person.look.scale = Vector3(1.5, 0.12, 1.3)
	_look.tint = 0.3

	Sfx.play(self, &"slam", _landing, 0.0, 1.2)
	Sfx.play(self, &"squish", _landing, 4.0)
	_splash(_landing + Vector3.UP * 0.15, 1.0)
	$Blood.global_position = _landing + Vector3.UP * 0.15
	$Blood.restart()
	Gore.pool(self, _head_on_floor(), 0.36, 12)
	Gore.pool(self, _landing, 0.7, 14, Gore.COFFEE)
	_add_spill()
	get_tree().call_group("camera_rig", "shake", 0.28)


func _rest() -> void:
	# Bounces a little, and stays flat.
	var bounce := exp(-_time * 7.0) * cos(_time * 26.0)
	_person.look.scale = FLAT + Vector3(0.25, -0.28, 0.18) * bounce
	if _time < REST_TIME:
		return
	CoffeeDose.play_at(self, BURP, _head_on_floor(), 2.0)
	$Fountain.global_position = _head_on_floor() + Vector3.UP * 0.12
	$Fountain.emitting = true
	_enter(Step.FOUNTAIN)


func _spout() -> void:
	var left := 1.0 - minf(_time / FOUNTAIN_TIME, 1.0)
	_person.look.scale = FLAT + Vector3(0, 0.09 * left * sin(_time * 38.0), 0)
	_look.amount = -0.2 + 0.15 * left * absf(sin(_time * 19.0))
	if left > 0.0:
		return
	$Fountain.emitting = false
	_person.look.scale = FLAT
	_enter(Step.DONE)
	finished.emit()


# --- Helpers ---

func _enter(step: Step) -> void:
	_step = step
	_time = 0.0


## Puts him with his belly on a point.
func _place(belly: Vector3) -> void:
	_person.global_transform = Transform3D(_basis, belly - _basis * Vector3(0, BELLY, 0))


func _aim_jet(power: float) -> void:
	var mouth := _look.mouth().origin
	var away := _basis.y.normalized()
	for part in [_jet, _mist]:
		part.global_position = mouth
		part.direction = away
	_jet.initial_velocity_max = 6.0 * power
	_jet.initial_velocity_min = 3.0 * power


func _bounce(index: int) -> void:
	if _normals[index] == Vector3.ZERO:
		return
	Sfx.play(self, &"impact", _points[index], 0.0, 1.3)
	Sfx.play(self, &"squish", _points[index], -8.0, 1.2)
	get_tree().call_group("camera_rig", "shake", 0.12)
	_splash(_points[index] - _normals[index] * 0.3, 0.4)
	# A coffee stain on the wall, but not on a wall that sinks away for the view.
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_basis.z.dot(_normals[index]) < 0.1:
		return
	var stain := Node3D.new()
	add_child(stain)
	stain.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, _normals[index])),
			_points[index] - _normals[index] * BODY_RADIUS)
	Gore.pool(stain, Vector3.ZERO, randf_range(0.18, 0.3), 9, Gore.COFFEE)


## Fires a copy of the splashes once.
func _splash(at: Vector3, amount: float) -> void:
	var copy: CPUParticles3D = $Splash.duplicate()
	copy.amount = maxi(roundi($Splash.amount * amount), 1)
	copy.finished.connect(copy.queue_free)
	add_child(copy)
	copy.global_position = at
	copy.emitting = true


func _head_on_floor() -> Vector3:
	var head := _person.look.bone_position("Head")
	return Vector3(head.x, _floor, head.z)


## Wet, so current from a broken computer simply runs through it.
func _add_spill() -> void:
	spill = preload("res://accidents/shared/spill.tscn").instantiate()
	spill.radius = 0.85
	spill.color = Color(Gore.COFFEE, 0.8)
	add_child(spill)
	spill.global_position = _landing


## The cup stays behind and breaks where he took off.
func _drop_cup() -> void:
	var mug: Node3D = $Mug
	mug.visible = true
	mug.global_position = _points[0]
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(mug, "global_position:y", _floor + 0.04, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(mug, "rotation", Vector3(PI / 2.0, 2.0, 0.0), 0.45)
	tween.tween_callback(Sfx.play.bind(self, &"clang", Vector3(_points[0].x, _floor, _points[0].z), -10.0, 1.8))
