@tool
class_name Blinds
extends MultiMeshInstance3D
## Venetian blind. The origin is at the top middle; the slats hang down.
## With left_drop and right_drop unequal it hangs crooked.

const SLAT := preload("res://office/look/blind_slat.tres")

@export var width: float = 1.66:
	set(value):
		width = value
		_build()
## How far it hangs down on the left and right, in metres.
@export var left_drop: float = 0.6:
	set(value):
		left_drop = value
		_build()
@export var right_drop: float = 0.6:
	set(value):
		right_drop = value
		_build()
@export_range(-80.0, 80.0, 1.0) var slat_angle: float = 35.0:
	set(value):
		slat_angle = value
		_build()
@export var spacing: float = 0.075:
	set(value):
		spacing = maxf(value, 0.02)
		_build()


func _ready() -> void:
	_build()


func _build() -> void:
	if not is_inside_tree():
		return
	var count := maxi(int(maxf(left_drop, right_drop) / spacing), 1)
	var mesh_list := MultiMesh.new()
	mesh_list.transform_format = MultiMesh.TRANSFORM_3D
	mesh_list.mesh = SLAT
	mesh_list.instance_count = count
	for i in count:
		var part := (i + 1.0) / count
		# The top slats still hang straight, towards the bottom more and more crooked.
		var left := -left_drop * part
		var right := -right_drop * part
		var roll := atan2(right - left, width)
		var angle := 0.0 if i == count - 1 else deg_to_rad(slat_angle)
		var slat_basis := Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, angle)
		# The bottom one is the heavy bottom rail.
		var thickness := 5.0 if i == count - 1 else 1.0
		slat_basis = slat_basis * Basis.from_scale(Vector3(width, thickness, 1.0))
		mesh_list.set_instance_transform(i, Transform3D(slat_basis, Vector3(0.0, (left + right) / 2.0, 0.0)))
	multimesh = mesh_list
