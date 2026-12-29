class_name Swoosh
extends MeshInstance3D
## A pale smear behind the hand during a swing, so that you see it from far away.

const LENGTH := 7

var _points: Array[Vector3] = []
var _source: Callable
var _left: float = 0.0
var _width: float = 0.05
var _mesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material_override = material


## `source` gives the position of the hand every step.
func start(source: Callable, seconds: float, width: float) -> void:
	_source = source
	_left = seconds
	_width = width
	_points.clear()


func stop() -> void:
	_left = 0.0
	_points.clear()
	_mesh.clear_surfaces()


func _process(delta: float) -> void:
	if _left <= 0.0 and _points.is_empty():
		return
	global_transform = Transform3D.IDENTITY
	_left -= delta
	if _left > 0.0:
		_points.append(_source.call())
	if _points.size() > LENGTH or _left <= 0.0:
		_points.pop_front()
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size():
		var share := float(i) / (_points.size() - 1)
		_mesh.surface_set_color(Color(Aim.COLOR, 0.55 * share))
		_mesh.surface_add_vertex(_points[i] + Vector3.UP * _width * share)
		_mesh.surface_set_color(Color(Aim.COLOR, 0.25 * share))
		_mesh.surface_add_vertex(_points[i] - Vector3.UP * _width * share)
	_mesh.surface_end()
