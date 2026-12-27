class_name PushButton
extends StaticBody3D
## Knop op een console. Indrukken met E als je ernaast staat, of erop schieten.
## Koppel het signal "pressed" in de editor aan wat hij moet doen.

signal pressed

@onready var _sensor: Area3D = $Sensor
@onready var _hint: Label3D = $Hint
@onready var _knob: MeshInstance3D = $Knob


func _ready() -> void:
	$Health.damaged.connect(press.unbind(1))


func _physics_process(_delta: float) -> void:
	_hint.visible = _user_nearby()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _user_nearby():
		press()


func press() -> void:
	pressed.emit()
	Sfx.play(self, &"button", global_position)
	var tween := create_tween()
	tween.tween_property(_knob, "position:y", 1.02, 0.05)
	tween.tween_property(_knob, "position:y", 1.08, 0.2)


func _user_nearby() -> bool:
	for body in _sensor.get_overlapping_bodies():
		if body is Player and not body.health.is_dead:
			return true
	return false
