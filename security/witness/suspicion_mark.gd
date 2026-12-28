class_name SuspicionMark
extends MeshInstance3D
## Teken boven iemands hoofd: een oogje dat opengaat bij verdenking, een
## uitroepteken als hij het zeker weet. Daarna een rood oog: hij heeft de speler
## gezien.

const SIZE := 0.54
const SHADER := preload("res://security/witness/suspicion_mark.gdshader")

var amount: float = 0.0
var alert: bool = false

const AMBER := Color(1.0, 0.68, 0.2)
const RED := Color(0.93, 0.24, 0.17)

var _is_red: bool = false

var _material := ShaderMaterial.new()


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	mesh = quad
	_material.shader = SHADER
	_material.render_priority = 10
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Hij haalt uit voor een zware klap: het teken wordt groot, licht en klopt.
func warn(on: bool) -> void:
	scale = Vector3.ONE * (1.9 + 0.25 * sin(Time.get_ticks_msec() * 0.03)) if on else Vector3.ONE
	_material.set_shader_parameter(&"mark_color", Color(1.0, 0.98, 0.86) if on else AMBER)


func display(new_amount: float, new_alert: bool, is_witness: bool = false) -> void:
	amount = new_amount
	alert = new_alert
	var is_red := is_witness and not alert and amount <= 0.02
	if is_red != _is_red:
		_is_red = is_red
		scale = Vector3.ONE * (0.72 if is_red else 1.0)
		_material.set_shader_parameter(&"mark_color", RED if is_red else AMBER)
	visible = alert or amount > 0.02 or is_red
	if visible:
		_material.set_shader_parameter(&"amount", 1.0 if _is_red else amount)
		_material.set_shader_parameter(&"alert", alert)
