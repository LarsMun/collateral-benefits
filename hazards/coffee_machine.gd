class_name CoffeeMachine
extends PushButton
## Koffieautomaat. Na sabotage krijgt de eerstvolgende klant alles in één keer.

const CAUSE := &"coffee"

## Zo lang moet iemand ervoor staan voordat er koffie komt.
@export var brew_time: float = 1.0
@export var blast_radius: float = 1.9

var sabotaged: bool = false

var _waiting: float = 0.0
var _served: bool = false
var _broken: bool = false

@onready var _customer_spot: Area3D = $CustomerSpot
@onready var _light: OmniLight3D = $Light
@onready var _body: Node3D = $Mesh


func press() -> void:
	if sabotaged or _broken:
		return
	sabotaged = true
	pressed.emit()
	Sfx.play(self, &"button", global_position)
	Sfx.play(self, &"hack", global_position, -4.0)
	_light.light_color = Color(1.0, 0.15, 0.05)
	_light.light_energy = 2.5


func can_use() -> bool:
	return not sabotaged and not _broken


func _physics_process(delta: float) -> void:
	super(delta)
	var customer := _find_customer()
	if customer == null or _broken:
		_waiting = 0.0
		_served = false
		return
	_waiting += delta
	if _waiting < brew_time or _served:
		return
	_served = true
	if sabotaged:
		_overload()
	else:
		Sfx.play(self, &"slurp", global_position)


func _find_customer() -> Guard:
	for body in _customer_spot.get_overlapping_bodies():
		if body is Guard and body.velocity.length() < 0.3:
			return body
	return null


func _overload() -> void:
	_broken = true
	get_tree().call_group("camera_rig", "watch", global_position, 3.5)
	Sfx.play(self, &"rattle", global_position, 4.0)
	var home := _body.position
	var tween := create_tween()
	for i in 14:
		tween.tween_property(_body, "position",
				home + Vector3(randf_range(-0.06, 0.06), 0.0, randf_range(-0.04, 0.04)), 0.05)
	tween.tween_property(_body, "position", home, 0.03)
	tween.tween_callback(_burst)


func _burst() -> void:
	var level := get_tree().current_scene
	var center := _customer_spot.global_position
	Sfx.play(self, &"explosion", global_position, 0.0, 1.3)
	Flash.burst(self, center + Vector3.UP * 1.2, Color(1.0, 0.7, 0.4), 8.0, 7.0)
	get_tree().call_group("camera_rig", "shake", 0.3)
	Gore.pool(level, Vector3(center.x, 0.0, center.z), 1.5, 26, Gore.COFFEE)
	Debris.burst(level, center + Vector3.UP, Gore.COFFEE, 14, true)
	_light.visible = false
	for body in get_tree().get_nodes_in_group("carriable"):
		if body.global_position.distance_to(center) <= blast_radius:
			Health.of(body).take_damage(INF, CAUSE)
