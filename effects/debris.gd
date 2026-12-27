class_name Debris
extends RigidBody3D
## Brokstuk dat wegvliegt, blijft liggen en daarna krimpt en verdwijnt.

const LIFETIME := 2.5

## Blijft liggen in plaats van te verdwijnen.
var permanent: bool = false


static func burst(parent: Node, origin: Vector3, color: Color, count: int,
		stay: bool = false) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	for i in count:
		var piece := Debris.new()
		piece.permanent = stay
		var size := Vector3.ONE * randf_range(0.12, 0.3)

		var box := BoxMesh.new()
		box.size = size
		box.material = material
		var visual := MeshInstance3D.new()
		visual.name = "Mesh"
		visual.mesh = box
		piece.add_child(visual)

		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		piece.add_child(collision)

		piece.collision_layer = 0
		piece.collision_mask = 1 # alleen world
		piece.position = origin + Vector3(
				randf_range(-0.3, 0.3), randf_range(-0.2, 0.3), randf_range(-0.3, 0.3))
		piece.linear_velocity = Vector3(
				randf_range(-4, 4), randf_range(2, 6), randf_range(-4, 4))
		piece.angular_velocity = Vector3(
				randf_range(-10, 10), randf_range(-10, 10), randf_range(-10, 10))
		parent.add_child(piece)
		piece.reset_physics_interpolation()


func _ready() -> void:
	if permanent:
		return
	var tween := create_tween()
	tween.tween_interval(LIFETIME)
	tween.tween_property($Mesh, "scale", Vector3.ONE * 0.01, 0.4)
	tween.tween_callback(queue_free)
