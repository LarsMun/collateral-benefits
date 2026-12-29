class_name ThrownItem
extends RigidBody3D
## Office item that someone holds, throws or drops. It stays on the ground and
## can be picked up again (group "throwables", hold_by), also by the player (Weapon).

enum Kind { STAPLER, MUG, BINDER, KEYBOARD, PLANT, BIN, SCREWDRIVER, CAKE_KNIFE, SCISSORS }

const GROUP := &"throwables"
const LAYER := 32
const SURROUNDINGS := 1 | 4
const DAMAGE := 34.0
const HIT_RADIUS := 0.42
## Height above the thrower's feet at which walls stop what he throws; the walls on screen are lower.
const WALL_CHECK := 1.1
## No more than this lie around; the oldest disappears.
const MAX_LYING := 24
## These take two hands.
const BIG: Array[Kind] = [Kind.KEYBOARD, Kind.PLANT, Kind.BIN]
const KEYBOARD_MESH := preload("res://world/furniture/meshes/computer_keyboard.res")
const BIN_MESH := preload("res://world/furniture/meshes/trash_bin.res")
const DESK_THINGS: Array[Kind] = [Kind.STAPLER, Kind.MUG, Kind.BINDER, Kind.KEYBOARD, Kind.PLANT]
const ROOM_THINGS: Dictionary[StringName, Array] = {
	&"Canteen": [Kind.MUG, Kind.MUG, Kind.PLANT, Kind.BIN],
	&"CopyRoom": [Kind.BINDER, Kind.STAPLER, Kind.BIN],
	&"MeetingRoom": [Kind.MUG, Kind.BINDER, Kind.PLANT],
}

static var _meshes: Dictionary[Kind, Mesh] = {}

var kind := Kind.STAPLER
var holder: Node3D
## Who threw.
var source: Node3D
var is_flying: bool = false
## This many times the player has hit with it, see Weapon.
var blows: int = 0
## Belongs to the office and does not clean itself up.
var is_placed: bool = false

var _missed: Array[Node3D] = []
var _length: float = 0.0
var _last_position: Vector3


static func make(parent: Node, item_kind: Kind, at: Vector3) -> ThrownItem:
	var item := ThrownItem.new()
	item.kind = item_kind
	parent.add_child(item)
	item.global_position = at
	item.reset_physics_interpolation()
	var lying := parent.get_tree().get_nodes_in_group(GROUP)
	if lying.size() > MAX_LYING:
		for old: ThrownItem in lying:
			if old.holder == null and not old.is_flying and not old.is_placed and old != item:
				old.queue_free()
				break
	return item


## What is lying here for the taking.
static func kind_near(tree: SceneTree, at: Vector3) -> Kind:
	for desk: Node3D in tree.get_nodes_in_group("workstations"):
		if desk.global_position.distance_to(at) < 3.0:
			return DESK_THINGS.pick_random()
	var room := Room.at(tree, at)
	return ROOM_THINGS.get(room.name if room != null else &"", [Kind.PLANT, Kind.BIN, Kind.BINDER]).pick_random()


func _init() -> void:
	add_to_group(GROUP)
	collision_layer = LAYER
	collision_mask = SURROUNDINGS
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 1.0
	mass = 0.8


func _ready() -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh_of(kind)
	var box := visual.mesh.get_aabb()
	visual.position = -box.get_center()
	_length = box.size.z
	add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.05)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	var material := PhysicsMaterial.new()
	material.bounce = 0.25
	material.friction = 0.8
	physics_material_override = material
	body_entered.connect(_on_body_entered)
	add_child(PickUp.new())


func is_big() -> bool:
	return kind in BIG


## Someone with a CharacterLook as `look` takes it in hand.
func hold_by(someone: Node3D) -> void:
	holder = someone
	is_flying = false
	freeze = true
	is_placed = false


## Neatly on a top or shelf, until someone takes it.
func lie_still(at: Vector3, yaw: float) -> void:
	is_placed = true
	freeze = true
	global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * (mesh_of(kind).get_aabb().size.y / 2.0 + 0.003))
	reset_physics_interpolation()


func let_go() -> void:
	holder = null
	freeze = false


## In an arc to a point. The further, the longer it is on its way.
func throw_at(point: Vector3, by: Node3D, spread: float = 0.12) -> void:
	let_go()
	source = by
	is_flying = true
	_missed.clear()
	_last_position = global_position
	point += Vector3(randfn(0.0, spread), randfn(0.0, spread * 0.6), randfn(0.0, spread))
	var offset := point - global_position
	var time := 0.3 + 0.07 * Vector2(offset.x, offset.z).length()
	linear_velocity = (offset - 0.5 * _gravity() * time * time) / time
	angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	Sfx.play(self, &"step", global_position, -2.0, 0.7)


## The player throws: tighter, and a knife with the tip forward.
func throw_by_player(point: Vector3, by: PlayerBody) -> void:
	throw_at(point, by, 0.0)
	var offset := point - global_position
	var flat := Vector2(offset.x, offset.z).length()
	var time := maxf(flat / Weapon.BLADE_SPEED, 0.04) if Weapon.is_blade(self) else 0.12 + flat / 11.0
	linear_velocity = (offset - 0.5 * _gravity() * time * time) / time
	if Weapon.is_blade(self) and linear_velocity.length() > 0.1:
		angular_velocity = Vector3.ZERO
		global_basis = Basis.looking_at(linear_velocity)
	reset_physics_interpolation()


static func _gravity() -> Vector3:
	return Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _physics_process(_delta: float) -> void:
	if holder != null:
		_follow_hand()
	elif is_flying:
		_look_for_hit()
	_last_position = global_position


func _follow_hand() -> void:
	if not is_instance_valid(holder) or (holder is Person and holder.is_helpless()):
		let_go()
		return
	var palm := StaffFightClips.grip_of(holder.look).global_transform.orthonormalized()
	if kind in [Kind.SCREWDRIVER, Kind.CAKE_KNIFE, Kind.SCISSORS]:
		# The handle in the hand, the blade sticks out.
		global_transform = palm * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, _length / 2.0 - 0.055))
	else:
		global_transform = palm.translated_local(Vector3(0.0, -0.05, 0.0))


func _look_for_hit() -> void:
	if source is PlayerBody:
		_look_for_people()
		return
	for body: Node3D in get_tree().get_nodes_in_group(&"player"):
		if _missed.has(body) or not body.has_method(&"receive_blow"):
			continue
		var health := Health.of(body)
		if health != null and health.is_dead:
			continue
		var feet := body.global_position
		var near := Geometry3D.get_closest_points_between_segments(
				_last_position, global_position, feet + Vector3.UP * 0.2, feet + Vector3.UP * 1.7)
		if near[0].distance_to(near[1]) < HIT_RADIUS:
			_hit(body, near[0])
			return


## Thrown by the player. The walls on screen are low, but not in reality.
func _look_for_people() -> void:
	var low := source.global_position.y + WALL_CHECK
	var way := PhysicsRayQueryParameters3D.create(Vector3(_last_position.x, low, _last_position.z),
			Vector3(global_position.x, low, global_position.z), 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(way)
	if not wall.is_empty() and _is_wall(wall.collider):
		global_position = _last_position
		linear_velocity = linear_velocity.bounce(wall.normal) * 0.25
		_on_body_entered(wall.collider)
		return
	for someone: Person in get_tree().get_nodes_in_group("people"):
		if someone.health.is_dead or someone.is_hidden:
			continue
		var hips := someone.look.bone_position("Hips")
		var head := someone.look.bone_position("Head") + Vector3.UP * 0.1
		var near := Geometry3D.get_closest_points_between_segments(_last_position, global_position, hips, head)
		if near[0].distance_to(near[1]) < HIT_RADIUS * 0.8:
			is_flying = false
			(source as PlayerBody).land_item(self, someone, near[0])
			return


func _hit(body: Node3D, at: Vector3) -> void:
	var by: Node3D = source if is_instance_valid(source) else self
	var blow := Blow.make(by, &"thrown", at, linear_velocity, DAMAGE)
	match body.receive_blow(blow):
		Blow.Result.HIT:
			is_flying = false
			linear_velocity = -linear_velocity * 0.2 + Vector3.UP
			Sfx.play(self, &"impact", at, -4.0, 1.4)
		Blow.Result.BLOCKED:
			is_flying = false
			if blow.source != by:
				queue_free() # knocked back: the player sends it back himself
			linear_velocity = linear_velocity.bounce(-blow.direction) * 0.35 + Vector3.UP
		_:
			_missed.append(body)


func _on_body_entered(_body: Node) -> void:
	if not is_flying:
		return
	is_flying = false
	linear_damp = 0.4
	Sfx.play(self, &"break" if kind in [Kind.MUG, Kind.PLANT] else &"clang", global_position, -10.0, 1.3)


static func mesh_of(item_kind: Kind) -> Mesh:
	if item_kind == Kind.KEYBOARD:
		return KEYBOARD_MESH
	if item_kind == Kind.BIN:
		return BIN_MESH
	# Sharp things lie along Z, with the tip towards -Z.
	if not _meshes.has(item_kind):
		var builder := FurnitureBuilder.new()
		match item_kind:
			Kind.STAPLER:
				builder.box("plastic_dark", Vector3(0.05, 0.025, 0.2), Vector3.ZERO)
				builder.box("accent_teal", Vector3(0.045, 0.045, 0.19), Vector3(0, 0.05, 0.01), 0.012, Vector3(-10, 0, 0))
				builder.box("chrome", Vector3(0.03, 0.02, 0.05), Vector3(0, 0.03, -0.08), 0.002)
			Kind.MUG:
				var profile: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.05, 0.11),
						Vector2(0.042, 0.11), Vector2(0.038, 0.02), Vector2(0.0, 0.02)]
				builder.lathe("ceramic", profile, Vector3.ZERO)
				builder.tube("ceramic", PackedVector3Array([Vector3(0.045, 0.09, 0), Vector3(0.09, 0.08, 0),
						Vector3(0.09, 0.04, 0), Vector3(0.045, 0.025, 0)]), 0.008)
			Kind.BINDER:
				builder.box("accent_blue", Vector3(0.075, 0.32, 0.29), Vector3.ZERO, 0.004)
				builder.box("paper", Vector3(0.055, 0.3, 0.02), Vector3(0, 0, -0.14), 0.002)
				builder.box("paper", Vector3(0.045, 0.12, 0.004), Vector3(0, 0.05, 0.146), 0.001)
			Kind.SCREWDRIVER:
				builder.cylinder("accent_mustard", 0.019, 0.12, Vector3(0, 0.019, 0.12), 0.005, 8, Vector3(-90, 0, 0))
				builder.cylinder("chrome", 0.007, 0.17, Vector3(0, 0.019, 0.0), 0.002, 8, Vector3(-90, 0, 0))
				builder.box("steel", Vector3(0.018, 0.005, 0.03), Vector3(0, 0.019, -0.18), 0.001)
			Kind.CAKE_KNIFE:
				builder.box("chrome", Vector3(0.042, 0.007, 0.26), Vector3(0, 0.012, -0.07), 0.002)
				builder.box("wood_edge", Vector3(0.03, 0.022, 0.13), Vector3(0, 0.012, 0.12), 0.006)
			Kind.SCISSORS:
				for side: float in [-1.0, 1.0]:
					builder.box("chrome", Vector3(0.016, 0.005, 0.17), Vector3(side * 0.007, 0.012, -0.06), 0.001, Vector3(0, side * 4.0, 0))
					var ring := PackedVector3Array()
					for i in 11:
						ring.append(Vector3(side * 0.03 + cos(i * TAU / 10.0) * 0.022, 0.012, 0.065 + sin(i * TAU / 10.0) * 0.034))
					builder.tube("accent_teal", ring, 0.007)
			Kind.PLANT:
				var pot: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.085, 0.13), Vector2(0.0, 0.12)]
				builder.lathe("cardboard", pot, Vector3.ZERO)
				for i in 9:
					var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 9.0)
					var height := 0.16 + 0.05 * (i % 3)
					builder.leaf("leaf", PackedVector3Array([Vector3.UP * 0.11, out * 0.06 + Vector3.UP * (0.11 + height * 0.7),
							out * 0.16 + Vector3.UP * (0.11 + height)]), 0.05)
		_meshes[item_kind] = builder.build()
	return _meshes[item_kind]


static func _is_wall(node: Node) -> bool:
	while node != null:
		if node.is_in_group("nav_static"):
			return true
		node = node.get_parent()
	return false
