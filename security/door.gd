class_name Door
extends Node3D
## Schuifdeur. Gaat open voor bewakers en voor een speler met de juiste keycard,
## en sluit zodra er niemand meer bij staat. Schuift langs zijn eigen X-as.

@export var needs_key: bool = true
@export var key: Keycard.Type = Keycard.Type.BLUE
@export var open_distance: float = 2.3
@export var speed: float = 5.0

var _was_open: bool = false

@onready var _panel: AnimatableBody3D = $Panel
@onready var _strip: MeshInstance3D = $Panel/Strip
@onready var _sensor: Area3D = $Sensor
@onready var _label: Label3D = $Label


func _ready() -> void:
	var color := Keycard.COLORS[key] if needs_key else Color(0.3, 0.9, 0.4)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.3
	_strip.material_override = material
	_label.modulate = color.lightened(0.35)
	_label.text = "%s keycard nodig" % Keycard.NAMES[key]


func _physics_process(delta: float) -> void:
	var open := false
	var refused := false
	for body in _sensor.get_overlapping_bodies():
		if _has_access(body):
			open = true
		else:
			refused = true
	_label.visible = refused and not open
	if open != _was_open:
		_was_open = open
		Sfx.play(self, &"door", global_position, -4.0)
	var goal := open_distance if open else 0.0
	_panel.position.x = move_toward(_panel.position.x, goal, speed * delta)


func _has_access(body: Node3D) -> bool:
	return not needs_key or body is Guard or (body is Player and body.has_key(key))
