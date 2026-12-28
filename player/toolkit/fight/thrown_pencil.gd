class_name ThrownPencil
extends Node3D
## Een potlood in de lucht. Blijft steken in wat het raakt, ook in mensen.
## Vliegt ook als iets wat de speler terugkaatst, zie `is_returned`.

signal landed

const SPEED := 17.0
const RANGE := 12.0
const GRAVITY := 4.0
## Voorbij zijn bereik valt hij snel.
const SPENT_GRAVITY := 30.0
const MAX_TIME := 3.0
const BLOCKERS := 1 | 4 # world, props
const PEOPLE := 8
## De muren in beeld zijn laag, maar in het echt gaan ze door tot het plafond.
const WALL_CHECK := 1.1
const HEAD_RADIUS := 0.3
## Alleen voor wat de speler terugkaatst: een potlood is altijd raak.
const DAMAGE := 60.0
const STEP := 1.0 / 60.0

var velocity: Vector3
var thrower: Consultant
## Een afgeweerd voorwerp, op weg terug naar de gooier.
var is_returned: bool = false
var is_flying: bool = true
## Wat hij geraakt heeft, of null.
var hit: Node3D

var _travelled: float = 0.0
var _time: float = 0.0
var _trail := MeshInstance3D.new()


static func launch(by: Consultant, start: Vector3, speed: Vector3, returned: bool = false) -> ThrownPencil:
	var pencil := ThrownPencil.new()
	pencil.thrower = by
	pencil.velocity = speed
	pencil.is_returned = returned
	pencil.position = start
	by.get_parent().add_child(pencil)
	return pencil


## Beginsnelheid met een lichte boog die precies op het doel uitkomt.
static func velocity_to(start: Vector3, target: Vector3) -> Vector3:
	var flat := Vector3(target.x - start.x, 0.0, target.z - start.z)
	var time := maxf(flat.length() / SPEED, 0.02)
	var result := flat.normalized() * SPEED
	result.y = (target.y - start.y) / time + 0.5 * GRAVITY * time
	return result


## Waar hij zou neerkomen. Voor de lijn tijdens het mikken.
static func landing(by: Consultant, start: Vector3, speed: Vector3) -> Vector3:
	var at := start
	for i in ceili(RANGE / SPEED / STEP):
		var next := at + speed * STEP
		var found := trace(by, at, next)
		if not found.is_empty():
			return found.position
		at = next
		speed.y -= GRAVITY * STEP
	return at


## Eerste botsing tussen twee punten, of leeg.
static func trace(by: Consultant, from: Vector3, to: Vector3) -> Dictionary:
	var space := by.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, BLOCKERS | PEOPLE)
	query.exclude = [by.get_rid()]
	query.hit_from_inside = true
	var found := space.intersect_ray(query)
	var low := by.global_position.y + WALL_CHECK
	if from.y > low:
		var under := PhysicsRayQueryParameters3D.create(
				Vector3(from.x, low, from.z), Vector3(to.x, minf(to.y, low), to.z), BLOCKERS)
		var wall := space.intersect_ray(under)
		if not wall.is_empty() and Reach._is_wall(wall.collider) and (found.is_empty() \
				or from.distance_to(wall.position) < from.distance_to(found.position)):
			return wall
	return found


func _ready() -> void:
	add_to_group("thrown_pencils")
	_build()
	_point_along(velocity)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta
	var next := global_position + velocity * delta
	var found := trace(thrower, global_position, next)
	if not found.is_empty() and found.collider is Person:
		if _hit_person(found.collider, found.position):
			return
	elif not found.is_empty():
		_stick(found)
		return
	_travelled += velocity.length() * delta
	velocity.y -= (GRAVITY if _travelled < RANGE else SPENT_GRAVITY) * delta
	if _travelled >= RANGE:
		velocity.x *= 0.9
		velocity.z *= 0.9
	global_position = next
	if is_returned:
		rotate_object_local(Vector3.RIGHT, 22.0 * delta)
	else:
		_point_along(velocity)
	if _time > MAX_TIME:
		queue_free()


## Onwaar: hij ontwijkt, dus het potlood vliegt door.
func _hit_person(someone: Person, at: Vector3) -> bool:
	if someone.health.is_dead:
		return false
	var head := someone.look.bone_position("Head") + Vector3.UP * 0.1
	var way := velocity.normalized()
	var nearest := Geometry3D.get_closest_point_to_segment(head, at - way * 0.2, at + way * 0.8)
	var is_head := nearest.distance_to(head) < HEAD_RADIUS
	var hurt := DAMAGE * randf_range(0.95, 1.1) if is_returned else Fight.DEADLY
	var blow := Blow.make(thrower, &"thrown", nearest, way, hurt)
	blow.force = randf_range(2.6, 3.8)
	var result := thrower.fight.deliver(someone, blow)
	if result == Blow.Result.DODGED:
		return false
	_land(someone)
	if result != Blow.Result.HIT:
		Sfx.play(self, &"clang", at, -12.0, 1.7)
		_drop()
		return true
	Sfx.play(self, &"squish", at, -6.0, 1.3)
	if is_returned:
		_drop()
	elif someone.health.is_dead and Fight.has_finisher():
		queue_free() # de afwerking heeft zijn eigen potlood
	else:
		_stay_in(someone, "Head" if is_head else "Chest", nearest)
	return true


## Vast aan een bot, dan gaat hij mee als het lichaam valt.
func _stay_in(someone: Person, bone: String, at: Vector3) -> void:
	var skeleton := someone.look._skeleton
	if not is_instance_valid(skeleton) or skeleton.find_bone(bone) < 0:
		queue_free()
		return
	var holder := BoneAttachment3D.new()
	skeleton.add_child(holder)
	holder.bone_name = bone
	var place := Transform3D(global_basis.orthonormalized(), at - velocity.normalized() * 0.16)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	reparent(holder)
	global_transform = place


func _stick(found: Dictionary) -> void:
	_land(found.collider)
	global_position = found.position
	if (found.normal as Vector3).y > 0.7:
		_lie_down()
		Sfx.play(self, &"button", global_position, -14.0, 1.6)
	elif is_returned:
		_drop()
	else:
		global_position -= velocity.normalized() * 0.09
		rotate_object_local(Vector3.RIGHT, randf_range(-0.25, 0.1))
		Sfx.play(self, &"stamp", global_position, -10.0, 1.5)


func _land(on: Node3D) -> void:
	hit = on
	is_flying = false
	_trail.visible = false
	set_physics_process(false)
	landed.emit()


## Valt langs wat hij raakte naar beneden.
func _drop() -> void:
	var ground := thrower.global_position.y
	var back := -Vector3(velocity.x, 0.0, velocity.z).normalized() * randf_range(0.2, 0.5)
	var tween := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", ground + 0.02, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "position:x", position.x + back.x, 0.35)
	tween.tween_property(self, "position:z", position.z + back.z, 0.35)
	tween.chain().tween_callback(_lie_down)


func _lie_down() -> void:
	global_position.y = thrower.global_position.y + 0.02
	global_rotation = Vector3(0.0, randf() * TAU, 0.0)


func _point_along(way: Vector3) -> void:
	if way.length() > 0.1:
		global_basis = Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)


## De punt wijst naar -Z. Iets groter dan echt, anders zie je hem niet.
func _build() -> void:
	if is_returned:
		_part(0.05, 0.05, 0.11, 0.0, Color("b9b2a0"))
	else:
		_part(0.012, 0.012, 0.2, 0.03, Color("c99a2e"))
		_part(0.0, 0.012, 0.045, -0.092, Color("2e2c29"))
		_part(0.013, 0.013, 0.025, 0.142, Color("c98d8d"))
	var streak := BoxMesh.new()
	streak.size = Vector3(0.014, 0.014, 0.7)
	_trail.mesh = streak
	_trail.position.z = 0.5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(Aim.COLOR, 0.35)
	_trail.material_override = material
	_trail.visible = not is_returned
	add_child(_trail)


func _part(top: float, bottom: float, length: float, at: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position.z = at
	node.rotation.x = -PI / 2.0 # de bovenkant wijst naar voren
	add_child(node)
