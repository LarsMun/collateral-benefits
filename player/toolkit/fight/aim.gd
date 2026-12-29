class_name Aim
extends Node3D
## Where the player points with the mouse: a small ring on the floor, and
## a thin line while aiming.

const FADE := 6.0
## This wide around someone the mouse counts as pointing at him.
const BODY_RADIUS := 0.35
const COLOR := Color("e9e4d4")

## Set by Fight: is the ring useful now?
var is_shown: bool = false

var _screen: Vector2
var _has_mouse: bool = false
var _alpha: float = 0.0
var _ring := MeshInstance3D.new()
var _line := MeshInstance3D.new()

## Set this before it enters the tree.
var _player: Consultant


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = 0.065
	ring.outer_radius = 0.09
	ring.rings = 24
	ring.ring_segments = 6
	_ring.mesh = ring
	_ring.scale.y = 0.2
	var line := BoxMesh.new()
	line.size = Vector3(0.016, 0.016, 1.0)
	_line.mesh = line
	for part: MeshInstance3D in [_ring, _line]:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		add_child(part)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_screen = event.position
		_has_mouse = true


func _process(delta: float) -> void:
	_alpha = move_toward(_alpha, 0.7 if is_shown else 0.0, FADE * delta)
	_ring.visible = _alpha > 0.0
	_ring.material_override.albedo_color = Color(COLOR, _alpha)
	if _ring.visible:
		_ring.global_position = point() + Vector3.UP * 0.03


## Point on the floor under the mouse, at the player's height. Without a camera
## straight ahead.
func point() -> Vector3:
	var ahead := _player.global_position - _player.global_basis.z * 3.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return ahead
	var origin := camera.project_ray_origin(_mouse())
	var ray := camera.project_ray_normal(_mouse())
	if ray.y > -0.01:
		return ahead
	return origin + ray * ((_player.global_position.y - origin.y) / ray.y)


## Flat direction in which he swings. Whoever points at someone means him,
## even if the point on the floor lies behind him.
func direction() -> Vector3:
	var someone := person()
	var offset := (someone.global_position if someone != null else point()) - _player.global_position
	offset.y = 0.0
	return offset.normalized() if offset.length() > 0.15 else -_player.global_basis.z


## Who stands under the mouse, or null.
func person() -> Person:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var best: Person = null
	var best_distance := INF
	for someone: Person in get_tree().get_nodes_in_group("people"):
		if someone.health.is_dead or someone.is_hidden:
			continue
		var feet := camera.unproject_position(someone.global_position)
		var head := camera.unproject_position(someone.look.bone_position("Head") + Vector3.UP * 0.1)
		var side := camera.unproject_position(someone.global_position + camera.global_basis.x * BODY_RADIUS)
		var distance := _mouse().distance_to(Geometry2D.get_closest_point_to_segment(_mouse(), feet, head))
		if distance < feet.distance_to(side) and distance < best_distance:
			best = someone
			best_distance = distance
	return best


func show_line(from: Vector3, to: Vector3) -> void:
	_line.visible = from.distance_to(to) > 0.2
	if _line.visible:
		_line.global_transform = Transform3D(Basis.looking_at(to - from), (from + to) / 2.0)
		_line.scale.z = from.distance_to(to)
		_line.material_override.albedo_color = Color(COLOR, 0.45)


func hide_line() -> void:
	_line.visible = false


func _mouse() -> Vector2:
	return _screen if _has_mouse else get_viewport().get_mouse_position()
