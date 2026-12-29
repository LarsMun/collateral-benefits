class_name AiPopup
extends Node3D
## Error message from the company AI, as a little window above the screen. Turns
## with the camera, so it can also be read at playing distance. The origin is the
## middle of the bottom edge.

const TEXT_COLOR := Color(0.72, 1.0, 0.92)
const BACK_COLOR := Color(0.015, 0.075, 0.08)
const EDGE_COLOR := Color(0.33, 0.62, 0.57)
const MARGIN := Vector2(0.24, 0.16)

var _label := Label3D.new()
var _back := MeshInstance3D.new()
var _edge := MeshInstance3D.new()
var _tween: Tween


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	_add_panel(_edge, EDGE_COLOR, 20)
	_add_panel(_back, BACK_COLOR, 21)
	_label.font_size = 64
	_label.pixel_size = 0.0027
	_label.width = 760.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.modulate = TEXT_COLOR
	_label.outline_size = 0
	_label.no_depth_test = true
	_label.render_priority = 22
	add_child(_label)


func say(text: String, seconds: float) -> void:
	_label.text = text
	var size := ThemeDB.fallback_font.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, _label.width, _label.font_size)
	var panel := size * _label.pixel_size + MARGIN
	(_back.mesh as QuadMesh).size = panel
	(_edge.mesh as QuadMesh).size = panel + Vector2.ONE * 0.035
	for part: Node3D in [_label, _back, _edge]:
		part.position.y = panel.y / 2.0
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_face_camera, 0.6, 1.0, 0.12)
	_tween.tween_method(_face_camera, 1.0, 1.0, seconds)
	_tween.tween_callback(hide)


func dismiss() -> void:
	if _tween:
		_tween.kill()
	visible = false


func current_text() -> String:
	return _label.text if visible else ""


func _face_camera(size: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_basis = camera.global_basis.orthonormalized().scaled_local(Vector3.ONE * size)


func _add_panel(panel: MeshInstance3D, color: Color, priority: int) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = priority
	panel.mesh = QuadMesh.new()
	panel.mesh.material = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
