class_name Ragdoll
extends Node
## Laat een CharacterLook met echte physics vallen: elf losse lichamen met
## gewrichten, die elk beeld de botten zetten. Bewust geen PhysicalBone3D: het
## skelet is honderd keer verkleind en per persoon ongelijk geschaald.
##
## Een gewone Node, zodat de lichamen los in de wereld staan en niet meebewegen
## met de Person.
##
## Het lichaam ligt stil: dan ruimt hij zichzelf op en blijft de houding staan als
## gewone animatie (zie CharacterLook._on_ragdoll_rest).

## Klaar met vallen. `in_air`: hij moest halverwege stoppen, zijn houding is onaf.
signal rested(in_air: bool)

const LAYER := 32
const MASK := 1 | 4 | LAYER
const PROPS := 4
const MAX_ACTIVE := 5
const MAX_SPEED := 6.5
const MAX_SPIN := 14.0
## Zo lang stil, of zo lang in totaal, en hij is klaar.
const STILL_TIME := 1.5
const MAX_TIME := 6.0
const STILL_SPEED := 0.12
## Hierna remt alles steeds meer af, zodat niets blijft trillen.
const CALM_FROM := 2.0
## Tot zo dicht bij de vloer mag het midden van een deel komen.
const FLOOR_MARGIN := 0.03
const SEAT_HEIGHT := 0.44

enum { PELVIS, CHEST, HEAD, UPPER_ARM_L, UPPER_ARM_R, LOWER_ARM_L, LOWER_ARM_R,
	UPPER_LEG_L, UPPER_LEG_R, LOWER_LEG_L, LOWER_LEG_R }

## "bone" stuurt het deel; het loopt van bot "from" naar bot "to". Een "box" heeft
## een vaste maat. "joint" is het bot waar hij aan "parent" vastzit: een kogel met
## "center" (middelste stand) en "swing", of een scharnier om "hinge".
const PARTS: Array[Dictionary] = [
	{"bone": "Body", "from": "Body", "to": "Abdomen", "box": Vector3(0.30, 0.22, 0.20), "mass": 12.0},
	{"bone": "Torso", "from": "Torso", "to": "Neck", "box": Vector3(0.31, 0.38, 0.21), "mass": 20.0,
		"parent": PELVIS, "joint": "Abdomen", "center": Vector3.UP, "swing": 34.0, "twist": 24.0},
	{"bone": "Head", "from": "Head", "to": "Head_end", "ball": 0.105, "mass": 5.0,
		"parent": CHEST, "joint": "Neck", "center": Vector3.UP, "swing": 42.0, "twist": 45.0},
	{"bone": "UpperArm.L", "from": "UpperArm.L", "to": "LowerArm.L", "radius": 0.05, "mass": 2.5,
		"parent": CHEST, "joint": "UpperArm.L", "center": Vector3(-0.6, -0.55, -0.5), "swing": 82.0, "twist": 60.0},
	{"bone": "UpperArm.R", "from": "UpperArm.R", "to": "LowerArm.R", "radius": 0.05, "mass": 2.5,
		"parent": CHEST, "joint": "UpperArm.R", "center": Vector3(0.6, -0.55, -0.5), "swing": 82.0, "twist": 60.0},
	{"bone": "LowerArm.L", "from": "LowerArm.L", "to": "Middle3.L", "radius": 0.042, "mass": 2.0,
		"parent": UPPER_ARM_L, "joint": "LowerArm.L", "hinge": Vector3.DOWN, "bend": 140.0},
	{"bone": "LowerArm.R", "from": "LowerArm.R", "to": "Middle3.R", "radius": 0.042, "mass": 2.0,
		"parent": UPPER_ARM_R, "joint": "LowerArm.R", "hinge": Vector3.UP, "bend": 140.0},
	{"bone": "UpperLeg.L", "from": "UpperLeg.L", "to": "LowerLeg.L", "radius": 0.075, "mass": 7.0,
		"parent": PELVIS, "joint": "UpperLeg.L", "center": Vector3(-0.2, -1, -0.75), "swing": 58.0, "twist": 22.0},
	{"bone": "UpperLeg.R", "from": "UpperLeg.R", "to": "LowerLeg.R", "radius": 0.075, "mass": 7.0,
		"parent": PELVIS, "joint": "UpperLeg.R", "center": Vector3(0.2, -1, -0.75), "swing": 58.0, "twist": 22.0},
	{"bone": "LowerLeg.L", "from": "LowerLeg.L", "to": "LowerLeg.L_end", "radius": 0.055, "mass": 4.5, "foot": true,
		"parent": UPPER_LEG_L, "joint": "LowerLeg.L", "hinge": Vector3.LEFT, "bend": 135.0},
	{"bone": "LowerLeg.R", "from": "LowerLeg.R", "to": "LowerLeg.R_end", "radius": 0.055, "mass": 4.5, "foot": true,
		"parent": UPPER_LEG_R, "joint": "LowerLeg.R", "hinge": Vector3.LEFT, "bend": 135.0},
]
## Botten die een deel volgen, ouders eerst.
const FOLLOWERS: Array[Array] = [
	["Body", PELVIS], ["Torso", CHEST], ["Head", HEAD],
	["UpperArm.L", UPPER_ARM_L], ["LowerArm.L", LOWER_ARM_L], ["UpperArm.R", UPPER_ARM_R], ["LowerArm.R", LOWER_ARM_R],
	["UpperLeg.L", UPPER_LEG_L], ["LowerLeg.L", LOWER_LEG_L], ["Foot.L", LOWER_LEG_L],
	["UpperLeg.R", UPPER_LEG_R], ["LowerLeg.R", LOWER_LEG_R], ["Foot.R", LOWER_LEG_R],
]
## Botten halverwege twee delen: zo buigt een taille of nek in plaats van te knikken.
const BETWEEN: Dictionary[String, Array] = {"Torso": ["Abdomen", PELVIS, CHEST], "Head": ["Neck", CHEST, HEAD]}

class Follower:
	var bone: int
	var part: int
	var other: int = -1
	## Plek van het bot in het deel, of (tussen twee delen) in het onderste.
	var offset: Vector3
	var turn: Basis
	var other_turn: Basis

static var _active: Array[Ragdoll] = []

var look: CharacterLook
var skeleton: Skeleton3D
var bodies: Array[RigidBody3D] = []

var _followers: Array[Follower] = []
var _joints: Array[RID] = []
var _pin: RID
var _pin_left: float = 0.0
## Meubels waar een deel bij het begin al in zat (benen onder een bureau): die
## tellen voor dat deel pas mee als hij eruit is.
var _inside: Array[Dictionary] = []
var _time: float = 0.0
var _still: float = 0.0
var _floor: float
var _is_done: bool = false
var _on_chair: bool = false


## Hoeveel lichamen er nu vallen.
static func active_count() -> int:
	return _active.size()


## `carried`: de snelheid die hij al had. `motion`: snelheid per bot uit de animatie.
static func start(on: CharacterLook, push: Vector3, at: Vector3, carried: Vector3, motion: Dictionary,
		is_seated: bool, has_head: bool) -> Ragdoll:
	if _active.size() >= MAX_ACTIVE:
		_calmest().stop()
	var ragdoll := Ragdoll.new()
	ragdoll.name = "Ragdoll"
	ragdoll.look = on
	ragdoll.skeleton = on._skeleton
	ragdoll.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	on.add_child(ragdoll)
	ragdoll._build(has_head)
	if is_seated:
		ragdoll._add_seat()
	ragdoll._kick(push, at, carried, motion)
	ragdoll.reset_physics_interpolation()
	_active.append(ragdoll)
	return ragdoll


## Zet een deel vast op zijn plek in de wereld, bijvoorbeeld met een potlood in de muur.
func pin(part: int, at: Vector3, seconds: float) -> void:
	unpin()
	_pin = PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_pin(_pin, bodies[part].get_rid(), bodies[part].global_transform.affine_inverse() * at, RID(), at)
	_pin_left = seconds


func unpin() -> void:
	if _pin.is_valid():
		PhysicsServer3D.free_rid(_pin)
		_pin = RID()


## Nu stoppen, waar hij ook is. `keep`: ook halverwege is deze houding goed, want
## hij gaat vanaf hier verder met een animatie.
func stop(keep: bool = false) -> void:
	if _is_done:
		return
	_is_done = true
	_active.erase(self)
	var is_resting := keep or _time > 0.6 and _speed() < 0.8 or _time >= MAX_TIME and not _is_standing()
	pose_bones(false)
	rested.emit(not is_resting)


func _exit_tree() -> void:
	_active.erase(self)
	unpin()
	for joint in _joints:
		PhysicsServer3D.free_rid(joint)
	_joints.clear()


func _process(_delta: float) -> void:
	if not _is_done:
		pose_bones(true)


func _physics_process(delta: float) -> void:
	if _is_done:
		return
	_time += delta
	if _pin.is_valid():
		_pin_left -= delta
		if _pin_left <= 0.0:
			unpin()
	if Engine.get_physics_frames() % 6 == 0:
		_release_from_furniture()
	if Engine.get_physics_frames() % 10 == 0 and not _pin.is_valid():
		_buckle()
	var calm := smoothstep(CALM_FROM, MAX_TIME - 1.0, _time) if not _pin.is_valid() and not _is_standing() else 0.0
	var asleep := true
	for body in bodies:
		body.linear_damp = lerpf(0.1, 4.0, calm)
		body.angular_damp = lerpf(1.6, 9.0, calm)
		body.linear_velocity = body.linear_velocity.limit_length(MAX_SPEED)
		body.angular_velocity = body.angular_velocity.limit_length(MAX_SPIN)
		asleep = asleep and body.sleeping
		# Vangnet; hoort nooit nodig te zijn.
		if body.global_position.y < _floor + FLOOR_MARGIN and _has_floor_below(body.global_position):
			body.global_position.y = _floor + FLOOR_MARGIN * 2.0
			body.linear_velocity.y = maxf(body.linear_velocity.y, 0.0)
	_still = _still + delta if _speed() < STILL_SPEED and not _is_standing() and (_on_chair or not _is_kneeling()) else 0.0
	if not _pin.is_valid() and (asleep and _time > 1.0 and not _is_standing() and (_on_chair or not _is_kneeling()) or _still >= STILL_TIME or _time >= MAX_TIME + (3.0 if _is_standing() else 0.0)):
		stop()


## Zet de botten naar de lichamen. Rekent met waar de Person nu staat, dus die mag
## bewegen zonder dat het lichaam meegaat.
func pose_bones(interpolated: bool) -> void:
	var space := _place_of(skeleton, interpolated)
	var into := space.affine_inverse()
	var turn := space.basis.orthonormalized().inverse()
	var places: Array[Transform3D] = []
	for body in bodies:
		places.append(_place_of(body, interpolated))
	for follower in _followers:
		var place := places[follower.part]
		var basis_now := place.basis.orthonormalized() * follower.turn
		if follower.other >= 0:
			basis_now = basis_now.slerp(places[follower.other].basis.orthonormalized() * follower.other_turn, 0.5)
		skeleton.set_bone_global_pose(follower.bone, Transform3D(turn * basis_now, into * (place * follower.offset)))


func _place_of(node: Node3D, interpolated: bool) -> Transform3D:
	return node.get_global_transform_interpolated() if interpolated else node.global_transform


func _speed() -> float:
	var fastest := 0.0
	for body in bodies:
		fastest = maxf(fastest, body.linear_velocity.length())
	return fastest


## Wie er het rustigst bij ligt, moet als eerste plaatsmaken.
static func _calmest() -> Ragdoll:
	var best := _active[0]
	for ragdoll in _active:
		if ragdoll._speed() - ragdoll._time < best._speed() - best._time:
			best = ragdoll
	return best


# --- Opbouw ---

func _build(has_head: bool) -> void:
	_floor = look.global_position.y
	var place := CharacterParts.placement(look.appearance.model)
	var to_model := place.basis.orthonormalized()
	var size: Vector3 = look._rig.scale
	var space := skeleton.global_transform
	var turn := space.basis.orthonormalized()
	var smooth := PhysicsMaterial.new()
	smooth.friction = 0.75

	var rest: Dictionary[String, Vector3] = {}
	for bone in skeleton.get_bone_count():
		rest[skeleton.get_bone_name(bone)] = (place * skeleton.get_bone_global_rest(bone)).origin * size

	var middles: Array[Vector3] = []
	for part: Dictionary in PARTS:
		var bone := skeleton.find_bone(part["bone"])
		var pose := skeleton.get_bone_global_pose(bone)
		var from := rest[part["from"]]
		var to := rest[part["to"]]
		var middle := (from + to) / 2.0
		var rest_turn := to_model * skeleton.get_bone_global_rest(bone).basis.orthonormalized()
		var body := RigidBody3D.new()
		body.mass = part["mass"]
		body.collision_layer = LAYER
		body.collision_mask = MASK
		body.continuous_cd = true
		body.physics_material_override = smooth
		body.angular_damp = 1.6
		_add_shape(body, part, from, to, has_head)
		body.basis = turn * pose.basis.orthonormalized() * rest_turn.inverse()
		body.position = space * pose.origin + body.basis * (middle - rest[part["bone"]])
		add_child(body)
		body.reset_physics_interpolation()
		middles.append(middle)
		bodies.append(body)

	for i in bodies.size():
		for j in i:
			bodies[i].add_collision_exception_with(bodies[j])
	for i in PARTS.size():
		if PARTS[i].has("parent"):
			_add_joint(PARTS[i], i, middles, rest)
	_follow(space, turn)
	_note_furniture()


func _add_shape(body: RigidBody3D, part: Dictionary, from: Vector3, to: Vector3, has_head: bool) -> void:
	var collision := CollisionShape3D.new()
	var along := to - from
	if part.has("box"):
		var box := BoxShape3D.new()
		box.size = part["box"] * Vector3(look._rig.scale.x, 1.0, look._rig.scale.z)
		collision.shape = box
	elif part.has("ball"):
		var ball := SphereShape3D.new()
		ball.radius = part["ball"] if has_head else 0.04
		collision.shape = ball
		if not has_head:
			collision.position = -along * 0.5
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = part["radius"]
		capsule.height = along.length() + capsule.radius
		collision.shape = capsule
		collision.basis = Basis(Quaternion(Vector3.UP, along.normalized()))
	body.add_child(collision)
	if part.has("foot"):
		var foot := CollisionShape3D.new()
		var sole := BoxShape3D.new()
		sole.size = Vector3(0.09, 0.07, 0.25)
		foot.shape = sole
		foot.position = along * 0.5 + Vector3(0, 0.015, -0.07)
		body.add_child(foot)


## Rechtstreeks via de server, want alleen daar mag je de middelste stand opgeven;
## een Joint3D neemt altijd de houding van dit moment als nulpunt.
func _add_joint(part: Dictionary, index: int, middles: Array[Vector3], rest: Dictionary[String, Vector3]) -> void:
	var parent: int = part["parent"]
	var pivot := rest[part["joint"]]
	var joint := PhysicsServer3D.joint_create()
	var parent_body := bodies[parent].get_rid()
	var body := bodies[index].get_rid()
	if part.has("hinge"):
		var axis: Vector3 = part["hinge"]
		var frame := Basis(Quaternion(Vector3.BACK, axis))
		PhysicsServer3D.joint_make_hinge(joint, parent_body, Transform3D(frame, pivot - middles[parent]),
				body, Transform3D(frame, pivot - middles[index]))
		PhysicsServer3D.hinge_joint_set_flag(joint, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		PhysicsServer3D.hinge_joint_set_param(joint, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, deg_to_rad(-2.0))
		PhysicsServer3D.hinge_joint_set_param(joint, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, deg_to_rad(part["bend"]))
	else:
		var along := (rest[part["to"]] - rest[part["from"]]).normalized()
		var center: Vector3 = (part["center"] as Vector3).normalized()
		var frame := Basis(Quaternion(Vector3.RIGHT, along))
		var middle := Basis(Quaternion(along, center)) * frame
		PhysicsServer3D.joint_make_cone_twist(joint, parent_body, Transform3D(middle, pivot - middles[parent]),
				body, Transform3D(frame, pivot - middles[index]))
		PhysicsServer3D.cone_twist_joint_set_param(joint, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, deg_to_rad(part["swing"]))
		PhysicsServer3D.cone_twist_joint_set_param(joint, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, deg_to_rad(part["twist"]))
	_joints.append(joint)


func _follow(space: Transform3D, turn: Basis) -> void:
	for pair: Array in FOLLOWERS:
		if BETWEEN.has(pair[0]):
			var between: Array = BETWEEN[pair[0]]
			_followers.append(_new_follower(between[0], between[1], between[2], space, turn))
		_followers.append(_new_follower(pair[0], pair[1], -1, space, turn))


func _new_follower(bone_name: String, part: int, other: int, space: Transform3D, turn: Basis) -> Follower:
	var follower := Follower.new()
	follower.bone = skeleton.find_bone(bone_name)
	follower.part = part
	follower.other = other
	var pose := skeleton.get_bone_global_pose(follower.bone)
	var world_turn := turn * pose.basis.orthonormalized()
	follower.offset = bodies[part].transform.affine_inverse() * (space * pose.origin)
	follower.turn = bodies[part].basis.inverse() * world_turn
	if other >= 0:
		follower.other_turn = bodies[other].basis.inverse() * world_turn
	return follower


## Stoelen hebben zelf geen botsing, dus zolang hij valt staat er hier een.
func _add_seat() -> void:
	_on_chair = true
	var seat := StaticBody3D.new()
	seat.collision_layer = LAYER
	seat.collision_mask = 0
	for size_and_place: Array in [
			[Vector3(0.44, 0.06, 0.42), Vector3(0, SEAT_HEIGHT - 0.06, 0)],
			[Vector3(0.4, 0.4, 0.05), Vector3(0, SEAT_HEIGHT + 0.32, 0.27)]]:
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size_and_place[0]
		collision.shape = box
		collision.position = size_and_place[1]
		seat.add_child(collision)
	seat.transform = look.global_transform.orthonormalized()
	add_child(seat)
	for part: int in [UPPER_LEG_L, UPPER_LEG_R, LOWER_LEG_L, LOWER_LEG_R]:
		bodies[part].add_collision_exception_with(seat)


func _kick(push: Vector3, at: Vector3, carried: Vector3, motion: Dictionary) -> void:
	var hit := CHEST
	for i in bodies.size():
		if bodies[i].position.distance_squared_to(at) < bodies[hit].position.distance_squared_to(at):
			hit = i
	var swerve := push.rotated(Vector3.UP, randf_range(-0.25, 0.25))
	var spin := Vector3(randf_range(-1.0, 1.0), randf_range(-2.0, 2.0), randf_range(-1.0, 1.0))
	for i in bodies.size():
		var body := bodies[i]
		# De romp krijgt de klap, de benen blijven achter.
		var share := 0.35 if i >= UPPER_LEG_L else 0.8
		if i == hit:
			share = 1.5
		var own: Vector3 = motion.get(PARTS[i]["bone"], Vector3.ZERO)
		body.linear_velocity = (carried + own.limit_length(3.0) + swerve * share * randf_range(0.85, 1.15)).limit_length(MAX_SPEED)
		body.angular_velocity = spin
	# Eén knie knikt eerder dan de andere: daardoor valt hij elke keer anders.
	var knee: int = [LOWER_LEG_L, LOWER_LEG_R].pick_random()
	bodies[knee].linear_velocity += look.global_basis.z.normalized() * randf_range(0.5, 1.8)


## Staat hij nog op zijn benen, los of tegen een muur? Over een bureau hangen telt niet.
func _is_standing() -> bool:
	var hips := bodies[PELVIS].global_position.y
	if hips - _floor < 0.55 \
			or hips - minf(bodies[LOWER_LEG_L].global_position.y, bodies[LOWER_LEG_R].global_position.y) < 0.4:
		return false
	var chest := bodies[CHEST].global_position
	if chest.y - hips > 0.2:
		return true
	# Voorover met zijn hoofd tegen de muur is ook staan, tenzij er een meubel onder zit.
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + Vector3.DOWN, PROPS)
	ray.hit_from_inside = true
	return look.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Niemand blijft slap overeind: de knieën knikken, en als dat niet helpt glijden de
## voeten weg.
func _buckle() -> void:
	if not _is_standing():
		if _time > 0.8 and not _on_chair and _is_kneeling():
			bodies[CHEST].apply_central_impulse(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 24.0 * _time)
		return
	var forward := -bodies[PELVIS].global_basis.z
	forward.y = 0.0
	var force := 1.0 + _time
	var slide := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * maxf(_time - 0.6, 0.0) * 5.0
	if _time > 0.6:
		_smooth_feet()
	for side in 2:
		var thigh := bodies[UPPER_LEG_L + side]
		var shin := bodies[LOWER_LEG_L + side]
		var knee := (thigh.global_position + shin.global_position) / 2.0
		shin.apply_impulse(forward * randf_range(3.0, 7.0) * force, knee - shin.global_position)
		thigh.apply_impulse(forward * randf_range(2.0, 5.0) * force, knee - thigh.global_position)
		shin.apply_central_impulse(slide)


## Rechtop op zijn knieën in evenwicht: dat houdt een lichaam niet vol.
func _is_kneeling() -> bool:
	var hips := bodies[PELVIS].global_position.y
	return hips - _floor > 0.33 and bodies[CHEST].global_position.y - hips > 0.2


func _smooth_feet() -> void:
	if bodies[LOWER_LEG_L].physics_material_override.friction == 0.0:
		return
	var ice := PhysicsMaterial.new()
	ice.friction = 0.0
	ice.rough = false
	for part: int in [LOWER_LEG_L, LOWER_LEG_R]:
		bodies[part].physics_material_override = ice


# --- Meubels waar hij al in zit ---

func _note_furniture() -> void:
	for i in bodies.size():
		var found: Dictionary[RID, bool] = {}
		for rid in _touching(bodies[i]):
			PhysicsServer3D.body_add_collision_exception(bodies[i].get_rid(), rid)
			found[rid] = true
		_inside.append(found)


func _release_from_furniture() -> void:
	for i in bodies.size():
		if _inside[i].is_empty():
			continue
		var touching := _touching(bodies[i])
		for rid: RID in _inside[i].keys():
			if rid not in touching:
				PhysicsServer3D.body_remove_collision_exception(bodies[i].get_rid(), rid)
				_inside[i].erase(rid)


func _touching(body: RigidBody3D) -> Array[RID]:
	var result: Array[RID] = []
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = PROPS
	for child in body.get_children():
		var collision := child as CollisionShape3D
		query.shape = collision.shape
		query.transform = body.global_transform * collision.transform
		for hit in look.get_world_3d().direct_space_state.intersect_shape(query, 8):
			if hit["rid"] not in result:
				result.append(hit["rid"])
	return result


## Is de vloer hier echt? Zo niet, dan valt hij gewoon door (een raam uit).
func _has_floor_below(point: Vector3) -> bool:
	var from := Vector3(point.x, _floor + 0.3, point.z)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.5, 1)
	return not look.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
