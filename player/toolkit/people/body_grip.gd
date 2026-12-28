class_name BodyGrip
extends Node
## Sleept iemand aan zijn voeten achter de speler aan. Het lichaam is zolang een
## liggende capsule die de natuurkunde om hoeken en langs meubels laat glijden.

const PACE := 0.55
## Zo ver van de speler liggen de voeten.
const ARM := 0.32
const RADIUS := 0.2
const HEIGHT := 0.26
const PULL := 130.0
const DAMPING := 14.0
## Zit hij klem, dan houdt dat de speler tegen.
const SLACK := 0.25
const MAX_STRETCH := 0.75
const RELEASE_TEXT := "ACTION_RELEASE"

var person: Person

var _body: RigidBody3D
var _half: float = 0.8
## Waar de persoon staat ten opzichte van de capsule.
var _offset: Transform3D
var _floor: float = 0.0
## De getuigen weten dat er gesleept wordt.
var _announced: bool = false

@onready var _player: Consultant = get_parent()


func _ready() -> void:
	Events.sabotage_stopped.connect(_on_sabotage_stopped)


func _exit_tree() -> void:
	let_go()


func is_dragging() -> bool:
	return person != null


func take(someone: Person) -> void:
	let_go()
	person = someone
	var feet := feet_position()
	var head := person.look.bone_position("Head")
	_floor = person.global_position.y
	var along := head - feet
	along.y = 0.0
	_half = clampf(along.length() / 2.0 + 0.1, 0.5, 1.0)
	var middle := feet + along.normalized() * _half
	var frame := Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)), Vector3(middle.x, _floor, middle.z))
	_offset = frame.affine_inverse() * person.global_transform.orthonormalized()
	_make_body(frame.translated(Vector3.UP * HEIGHT))
	person.woke_up.connect(let_go)
	person.tree_exiting.connect(let_go)
	PeopleClips.play(person.look, PeopleClips.DRAGGED, 0.3)
	_announced = false


## Laat hem liggen waar hij ligt. Mag altijd, ook als er niemand is.
func let_go() -> void:
	if person == null:
		return
	var dropped := person
	person = null
	dropped.woke_up.disconnect(let_go)
	dropped.tree_exiting.disconnect(let_go)
	_body.queue_free()
	_body = null
	PeopleClips.finish(dropped.look)
	if _announced:
		_announced = false
		Events.sabotage_stopped.emit(_drag_of(dropped), _player)


func feet_position() -> Vector3:
	if _body != null:
		return _body.global_transform * Vector3(0, 0, -_half)
	return (person.look.bone_position("Foot.L") + person.look.bone_position("Foot.R")) / 2.0


## Deel van de wandelsnelheid dat overblijft in deze richting.
func pace_toward(direction: Vector3) -> float:
	var away := _player.global_position - feet_position()
	away.y = 0.0
	if direction.dot(away) <= 0.0:
		return PACE
	return PACE * clampf(1.0 - (away.length() - ARM - SLACK) / (MAX_STRETCH - SLACK), 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	if person == null:
		return
	# Pas nu, want het oppakken zelf is dan ook klaar en gemeld.
	if not _announced and not _player.pencil.is_working():
		_announced = true
		Events.sabotage_started.emit(_drag_of(person), _player)
	var feet := feet_position()
	var toward := feet - _player.global_position
	toward.y = 0.0
	var goal := _player.global_position + toward.limit_length(ARM)
	var arm := feet - _body.global_position
	var pull := (goal - feet) * PULL - (_body.linear_velocity + _body.angular_velocity.cross(arm)) * DAMPING
	pull.y = 0.0
	_body.apply_force(pull, arm)

	var along := _body.global_basis.z
	var frame := Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)),
			Vector3(_body.global_position.x, _floor, _body.global_position.z))
	person.global_transform = frame * _offset


func _make_body(at: Transform3D) -> void:
	_body = RigidBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = person.collision_mask
	_body.gravity_scale = 0.0
	_body.linear_damp = 5.0
	_body.angular_damp = 3.0
	_body.can_sleep = false
	_body.axis_lock_linear_y = true
	_body.axis_lock_angular_x = true
	_body.axis_lock_angular_z = true
	var smooth := PhysicsMaterial.new()
	smooth.friction = 0.0
	_body.physics_material_override = smooth
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = _half * 2.0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.rotation.x = PI / 2.0
	_body.add_child(collision)
	_body.transform = at
	add_child(_body)


func _drag_of(someone: Person) -> Sabotage:
	var actions := PersonActions.of(someone)
	return actions.drag if actions != null else null


## Ander werk (een kast openen) is afgebroken, maar hij sleept nog steeds.
func _on_sabotage_stopped(sabotage: Sabotage, actor: Node3D) -> void:
	if person != null and actor == _player and sabotage != _drag_of(person):
		_announced = false
