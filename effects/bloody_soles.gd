class_name BloodySoles
extends Node
## Wie door bloed loopt, laat een stap of acht afdrukken achter die vervagen.
## Hangt onder elke CharacterLook, dus ook onder die van de speler.

const STEPS := 8
const STRIDE := 0.5
const FOOT_SIDE := 0.1
const CHECK_TIME := 0.1

## Hoeveel afdrukken er nog komen.
var left: int = 0

var _is_left_foot: bool = false
var _is_suspicious: bool = true
var _last: Vector3
var _wait: float = randf() * CHECK_TIME

@onready var _look: CharacterLook = get_parent()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_TIME
		_check()
	if left <= 0 or _look.is_limp or _look.action == CharacterLook.Action.DEAD:
		return
	var way := _look.global_position - _last
	way.y = 0.0
	if way.length() < STRIDE:
		return
	_last = _look.global_position
	var strength := left / float(STEPS)
	left -= 1
	_is_left_foot = not _is_left_foot
	var side := way.normalized().cross(Vector3.UP) * (-FOOT_SIDE if _is_left_foot else FOOT_SIDE)
	var place := _last + side
	BloodLayer.of(_look).footprint(place, atan2(-way.x, -way.z) + randf_range(-0.12, 0.12), _is_left_foot, strength)
	if _is_suspicious:
		Stain.leave(BloodLayer.of(_look), place, 0.1 * strength, true, false)


func _check() -> void:
	var place := _look.global_position
	for stain: Stain in get_tree().get_nodes_in_group("stains"):
		var offset := stain.global_position - place
		# Een druppel is te klein om in te stappen.
		if stain.is_wet and stain.size >= 0.2 and absf(offset.y) < 0.2 and Vector2(offset.x, offset.z).length() < stain.size * 0.9 + 0.1:
			if left < STEPS:
				_last = place
			left = STEPS
			_is_suspicious = stain.is_suspicious
			return
