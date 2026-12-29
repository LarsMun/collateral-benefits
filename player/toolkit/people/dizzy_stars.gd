class_name DizzyStars
extends Node3D
## Little stars above whoever is unconscious. A dead person has none: that is how you tell the difference.

const COUNT := 4
const RADIUS := 0.32

var person: Person

var _time: float = 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in COUNT:
		var star := MeshInstance3D.new()
		star.mesh = StarMesh.get_mesh()
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(star)
	visible = false


func _process(delta: float) -> void:
	visible = person.is_unconscious() and not person.is_hidden and person.look.visible
	if not visible:
		_time = 0.0
		return
	_time += delta
	global_position = person.look.bone_position("Head") + Vector3.UP * 0.3
	for i in COUNT:
		var angle := _time * 4.0 + TAU * i / COUNT
		var star: Node3D = get_child(i)
		star.position = Vector3(cos(angle) * RADIUS, 0.05 * sin(angle * 2.0), sin(angle) * RADIUS)
		star.scale = Vector3.ONE * smoothstep(0.15, 0.5, _time)
