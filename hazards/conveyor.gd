class_name Conveyor
extends MeshInstance3D
## Lopende band. Neemt speler en bewakers mee langs zijn eigen X-as.
## De maat van de PlaneMesh is de maat van de band.

@export var speed: float = 5.0
@export var running: bool = true

var _offset: float = 0.0
var _hum: AudioStreamPlayer
var _material: ShaderMaterial


func _ready() -> void:
	_material = material_override.duplicate()
	material_override = _material
	_update()


## Aan of uit.
func toggle() -> void:
	running = not running
	_update()


## De andere kant op.
func reverse() -> void:
	rotate_y(PI)
	reset_physics_interpolation()


func _process(delta: float) -> void:
	if running:
		_offset += speed * delta
		_material.set_shader_parameter("offset", _offset)


func _physics_process(_delta: float) -> void:
	if not running:
		return
	var half := (mesh as PlaneMesh).size / 2.0
	for body: CharacterBody3D in get_tree().get_nodes_in_group("carriable"):
		var spot := to_local(body.global_position)
		if absf(spot.x) < half.x and absf(spot.z) < half.y and absf(spot.y) < 0.5:
			body.carried += global_basis.x * speed
			if body is Guard:
				get_tree().call_group("camera_rig", "watch", body.global_position, 0.5)


func _update() -> void:
	_material.set_shader_parameter("glow", 1.0 if running else 0.0)
	if running and _hum == null:
		_hum = Sfx.loop(self, &"belt", -26.0)
	elif not running and _hum:
		_hum.queue_free()
		_hum = null
