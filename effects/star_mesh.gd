class_name StarMesh
extends RefCounted
## A small yellow star that always faces the camera: dizziness after a slip or
## a blow. One mesh, shared by everyone.

static var _mesh: ArrayMesh


## Five points.
static func get_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var points: PackedVector3Array = []
	for i in 10:
		var ends: Array[Vector3] = []
		for step: int in [i, i + 1]:
			var reach := 0.085 if step % 2 == 0 else 0.036
			ends.append(Vector3(sin(step * TAU / 10.0), cos(step * TAU / 10.0), 0.0) * reach)
		points.append_array([Vector3.ZERO, ends[0], ends[1]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.82, 0.25)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	_mesh.surface_set_material(0, material)
	return _mesh
