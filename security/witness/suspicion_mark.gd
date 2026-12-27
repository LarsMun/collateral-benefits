class_name SuspicionMark
extends MeshInstance3D
## Teken boven iemands hoofd: een oogje dat opengaat bij verdenking, een
## uitroepteken als hij het zeker weet.

const SIZE := 0.54
const SHADER := preload("res://security/witness/suspicion_mark.gdshader")

var amount: float = 0.0
var alert: bool = false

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


func display(new_amount: float, new_alert: bool) -> void:
	amount = new_amount
	alert = new_alert
	visible = alert or amount > 0.02
	if visible:
		_material.set_shader_parameter(&"amount", amount)
		_material.set_shader_parameter(&"alert", alert)
