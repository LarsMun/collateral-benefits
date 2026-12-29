class_name LooseItem
extends RigidBody3D
## Something someone loses when he falls: clipboard, mug, glasses, or his head.
## Falls, rolls out and stays down.

const MAX_ITEMS := 30
const MAX_TIME := 8.0
const MAX_SPEED := 7.0

static var _items: Array[LooseItem] = []

var _time: float = 0.0
var _still: float = 0.0


## Makes one loose body out of visible parts. They are already in place in the
## world: [mesh, transform, materials]. `ball` greater than 0: rolls like a ball.
static func drop(parent: Node, parts: Array[Array], velocity: Vector3, spin: Vector3, weight: float = 0.3,
		ball: float = 0.0) -> LooseItem:
	var item := LooseItem.new()
	item.mass = weight
	item.collision_layer = Ragdoll.LAYER
	item.collision_mask = 1 | 4
	item.continuous_cd = true
	var first: Transform3D = parts[0][1]
	var bounds: AABB = (parts[0][0] as Mesh).get_aabb()
	var frame := Transform3D(first.basis.orthonormalized(), first * bounds.get_center())
	for part: Array in parts:
		var node := MeshInstance3D.new()
		node.mesh = part[0]
		node.transform = frame.affine_inverse() * (part[1] as Transform3D)
		for i in (part[2] as Array).size():
			node.set_surface_override_material(i, part[2][i])
		item.add_child(node)
	var collision := CollisionShape3D.new()
	if ball > 0.0:
		var sphere := SphereShape3D.new()
		sphere.radius = ball
		collision.shape = sphere
		item.angular_damp = 1.2
	else:
		var box := BoxShape3D.new()
		box.size = (bounds.size * first.basis.get_scale()).max(Vector3.ONE * 0.02)
		collision.shape = box
		item.angular_damp = 0.6
	item.add_child(collision)
	item.top_level = true
	item.transform = frame
	item.linear_velocity = velocity.limit_length(MAX_SPEED)
	item.angular_velocity = spin
	parent.add_child(item)
	item.reset_physics_interpolation()
	return item


func _enter_tree() -> void:
	_items.append(self)
	if _items.size() > MAX_ITEMS:
		_items[0].queue_free()
		_items.remove_at(0)


func _exit_tree() -> void:
	_items.erase(self)


func _physics_process(delta: float) -> void:
	_time += delta
	_still = _still + delta if linear_velocity.length() < 0.05 and angular_velocity.length() < 0.2 else 0.0
	if _still > 0.6 or _time > MAX_TIME:
		freeze = true
		collision_layer = 0
		set_physics_process(false)
