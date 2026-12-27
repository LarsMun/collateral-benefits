class_name Crane
extends Node3D
## Magneetkraan op een rail langs zijn eigen X-as. Pakt een bewaker op aan zijn
## wapen, en laat hem vallen waar je de magneet uitzet.

@export var travel: float = 8.0
@export var speed: float = 2.8
@export var grab_radius: float = 1.6
## Zo hoog hangt een bewaker boven de vloer.
@export var hang_height: float = 1.5

var _magnet_on: bool = false
var _at_far_side: bool = false
var _held: Guard
var _swing: float = 0.0
var _hum: AudioStreamPlayer

@onready var _cart: Node3D = $Cart
@onready var _glow: OmniLight3D = $Cart/Glow
@onready var _field: MeshInstance3D = $Cart/Field


func toggle_magnet() -> void:
	_magnet_on = not _magnet_on
	_glow.visible = _magnet_on
	_field.visible = _magnet_on
	if _magnet_on:
		_hum = Sfx.loop(self, &"magnet", -16.0)
		return
	_hum.queue_free()
	if is_instance_valid(_held):
		_held.release()
	_held = null


## Stuurt de kraan naar de andere kant van de rail.
func toggle_side() -> void:
	_at_far_side = not _at_far_side
	Sfx.play(self, &"door", _cart.global_position)


func _physics_process(delta: float) -> void:
	var goal := travel if _at_far_side else 0.0
	var before := _cart.position.x
	_cart.position.x = move_toward(before, goal, speed * delta)
	var moved := (_cart.position.x - before) / delta
	_swing = lerpf(_swing, -moved * 0.09, 1.0 - exp(-3.0 * delta))

	if _magnet_on and not is_instance_valid(_held):
		_try_grab()
	if is_instance_valid(_held):
		_carry(delta)


func _try_grab() -> void:
	for guard: Guard in get_tree().get_nodes_in_group("guards"):
		var offset := guard.global_position - _cart.global_position
		if Vector2(offset.x, offset.z).length() <= grab_radius and guard.global_position.y > -0.5:
			_held = guard
			guard.grab()
			Sfx.play(self, &"clang", _cart.global_position, 2.0)
			return


func _carry(delta: float) -> void:
	var spot := _cart.global_position
	spot.y = global_position.y + hang_height
	spot += global_basis.x * _swing * 1.5
	_held.global_position = _held.global_position.lerp(spot, 1.0 - exp(-7.0 * delta))
	_held.rotation.z = _swing
	get_tree().call_group("camera_rig", "watch", _held.global_position, 1.5)
	_held.rotation.y += 0.8 * delta
