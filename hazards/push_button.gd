class_name PushButton
extends StaticBody3D
## Knop op een console. Indrukken met E als je ernaast staat, of erop schieten.
## Koppel het signal "pressed" in de editor aan wat hij moet doen.

signal pressed

## Tekst achter de E, handig als er meer knoppen staan.
@export var label: String = ""

@onready var _sensor: Area3D = $Sensor
@onready var _hint: Label3D = $Hint
@onready var _knob: MeshInstance3D = $Knob


func _ready() -> void:
	add_to_group("buttons")
	if label:
		_hint.text = "E  %s" % label
	$Health.damaged.connect(press.unbind(1))


func _physics_process(_delta: float) -> void:
	_hint.visible = can_use() and _is_chosen()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and can_use() and _is_chosen():
		press()


func press() -> void:
	pressed.emit()
	Sfx.play(self, &"button", global_position)
	var tween := create_tween()
	tween.tween_property(_knob, "position:y", 1.02, 0.05)
	tween.tween_property(_knob, "position:y", 1.08, 0.2)


## Te gebruiken door varianten die soms niet te bedienen zijn.
func can_use() -> bool:
	return true


## Waar als de speler hier staat en geen andere knop dichterbij is.
func _is_chosen() -> bool:
	var user := _user()
	if user == null:
		return false
	var distance := global_position.distance_to(user.global_position)
	for other: PushButton in get_tree().get_nodes_in_group("buttons"):
		if other != self and other.can_use() and other._user() \
				and other.global_position.distance_to(user.global_position) < distance:
			return false
	return true


func _user() -> Player:
	for body in _sensor.get_overlapping_bodies():
		if body is Player and not body.health.is_dead:
			return body
	return null
