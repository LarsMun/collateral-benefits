class_name StripCurtain
extends Node3D
## Strokengordijn in een deuropening. Houdt niemand tegen, ook geen blikken.
## Wie erdoor loopt, duwt de stroken voor zich uit. Hangt vanaf het nulpunt;
## de opening loopt langs de x-as.

const STRIP := preload("res://office/furniture/meshes/curtain_strip.res")
const WIDTH := 1.42
const COUNT := 9
const REACH := 0.75
const PUSH := 0.75

var _strips: Array[MeshInstance3D] = []
var _bodies: Array[Node3D] = []
var _is_still: bool = true


func _ready() -> void:
	for i in COUNT:
		var strip := MeshInstance3D.new()
		strip.mesh = STRIP
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.position = Vector3(((i + 0.5) / COUNT - 0.5) * WIDTH, 0, 0.008 * (i % 2))
		add_child(strip)
		_strips.append(strip)


func _process(delta: float) -> void:
	_bodies.clear()
	for group: StringName in [&"player", &"people"]:
		for body: Node3D in get_tree().get_nodes_in_group(group):
			if body.global_position.distance_to(global_position) < 3.5:
				_bodies.append(body)
	if _bodies.is_empty() and _is_still:
		return
	_is_still = true
	for strip in _strips:
		var angle := lerpf(strip.rotation.x, _wanted(strip.position.x), 1.0 - exp(-7.0 * delta))
		strip.rotation.x = angle
		_is_still = _is_still and absf(angle) < 0.002


func _wanted(x: float) -> float:
	var result := 0.0
	for body in _bodies:
		var place := to_local(body.global_position)
		if absf(place.z) > REACH or absf(place.x - x) > 0.38:
			continue
		# Vanaf de kant waar hij vandaan komt; stilstaand vanaf waar hij staat.
		var speed := 0.0
		if body is CharacterBody3D:
			speed = (global_basis.inverse() * (body as CharacterBody3D).velocity).z
		var direction := signf(speed) if absf(speed) > 0.2 else -signf(place.z)
		result = -direction * PUSH * (1.0 - absf(place.z) / REACH)
	return result
