class_name SecurityCamera
extends Destructible
## Beveiligingscamera op een paal. Zwaait heen en weer en zet het alarm aan
## als hij de speler te lang ziet. Kijkt langs zijn eigen -Z-as.

@export var sight_range: float = 8.0
@export_range(10.0, 120.0, 5.0) var sight_angle: float = 45.0
## Totale hoek waarover hij heen en weer draait.
@export_range(0.0, 180.0, 5.0) var sweep_angle: float = 80.0
@export var sweep_speed_degrees: float = 25.0
## Tijd in beeld voordat het alarm afgaat.
@export var detection_time: float = 1.0
@export_flags_3d_physics var sight_blockers: int = 1 # world

const EYE_HEIGHT := 1.0
const CONE_RAYS := 24
const CALM_COLOR := Color(0.3, 1.0, 0.5, 0.22)
const ALERT_COLOR := Color(1.0, 0.15, 0.1, 0.45)

var _detection: float = 0.0
var _sweep_direction: float = 1.0
var _cone := ImmediateMesh.new()
var _cone_material := StandardMaterial3D.new()

@onready var _head: Node3D = $Head
@onready var _player: Node3D = get_tree().get_first_node_in_group("player")
@onready var _alarm: Alarm = get_tree().get_first_node_in_group("alarm")


func _ready() -> void:
	super()
	_cone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	$Cone.mesh = _cone


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return
	var sees := _can_see(_player)
	if sees:
		_detection = minf(_detection + delta, detection_time)
		if _detection >= detection_time and _alarm:
			_alarm.trigger(_player.global_position)
	else:
		_detection = maxf(_detection - delta, 0.0)
		_sweep(delta)
	_draw_cone()


## Zet de bewaker die nu in beeld is te boek als indringer. Voor een hackterminal.
func hack() -> void:
	var best: Guard = null
	var best_angle := INF
	for guard: Guard in get_tree().get_nodes_in_group("guards"):
		if not _can_see(guard):
			continue
		var angle := (-_head.global_basis.z).angle_to(guard.global_position - global_position)
		if angle < best_angle:
			best = guard
			best_angle = angle
	if best == null or health.is_dead:
		Sfx.play_ui(self, &"denied", -4.0)
		return
	Sfx.play_ui(self, &"hack", -2.0)
	best.mark_as_intruder()
	get_tree().call_group("camera_rig", "watch", best.global_position, 2.0)


func _sweep(delta: float) -> void:
	var limit := deg_to_rad(sweep_angle / 2.0)
	_head.rotation.y += _sweep_direction * deg_to_rad(sweep_speed_degrees) * delta
	if absf(_head.rotation.y) >= limit:
		_head.rotation.y = clampf(_head.rotation.y, -limit, limit)
		_sweep_direction = -signf(_head.rotation.y)


func _can_see(body: Node3D) -> bool:
	if not is_instance_valid(body):
		return false
	var to_player := body.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > sight_range:
		return false
	if (-_head.global_basis.z).angle_to(to_player) > deg_to_rad(sight_angle / 2.0):
		return false
	return _look(body.global_position + Vector3.UP * EYE_HEIGHT).is_empty()


func _look(target: Vector3) -> Dictionary:
	var eye := global_position + Vector3.UP * EYE_HEIGHT
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(eye, target, sight_blockers))


## Tekent op de vloer wat de camera echt ziet; muren kappen de kegel af.
func _draw_cone() -> void:
	_cone_material.albedo_color = CALM_COLOR.lerp(ALERT_COLOR, _detection / detection_time)
	var eye := global_position + Vector3.UP * EYE_HEIGHT
	var forward := -_head.global_basis.z
	var half := deg_to_rad(sight_angle / 2.0)

	var points: Array[Vector3] = []
	for i in CONE_RAYS + 1:
		var angle := lerpf(-half, half, float(i) / CONE_RAYS)
		var end := eye + forward.rotated(Vector3.UP, angle) * sight_range
		var hit := _look(end)
		if hit:
			end = hit.position
		end.y = global_position.y + 0.04
		points.append(to_local(end))

	_cone.clear_surfaces()
	_cone.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _cone_material)
	for i in CONE_RAYS:
		_cone.surface_add_vertex(Vector3.UP * 0.04)
		_cone.surface_add_vertex(points[i])
		_cone.surface_add_vertex(points[i + 1])
	_cone.surface_end()
