class_name Accident
extends Node3D
## Base for every accident. Handles the build-up: armed, run-up, near miss,
## strike. Make a subclass per accident and fill in the _on_ functions.

enum Phase { IDLE, ARMED, BUILDUP, NEAR_MISS, STRIKE, DONE }

## Cause for the accident report.
@export var cause: StringName = &"accident"
## Time between the trigger and the strike. This is when the player sees it coming.
@export var buildup_time: float = 1.2
## This many times it still just goes well first.
@export var near_misses: int = 1

var phase: Phase = Phase.IDLE

@onready var _near_misses_left: int = near_misses


func arm() -> void:
	if phase == Phase.IDLE:
		_set_phase(Phase.ARMED)


func disarm() -> void:
	if phase != Phase.STRIKE and phase != Phase.DONE:
		_set_phase(Phase.IDLE)


## The victim sets the accident in motion himself.
func trigger(victim: Node3D) -> void:
	if phase != Phase.ARMED:
		return
	_set_phase(Phase.BUILDUP)
	_on_buildup(victim)
	await get_tree().create_timer(buildup_time, false, true).timeout
	if phase != Phase.BUILDUP:
		return # made harmless in the meantime
	if not _is_alive(victim) or not _in_reach(victim):
		_set_phase(Phase.ARMED)
		return
	if _near_misses_left > 0:
		_near_misses_left -= 1
		_set_phase(Phase.NEAR_MISS)
		_on_near_miss(victim)
		_set_phase(Phase.ARMED)
		return
	_strike(victim)


## Strikes at once, without run-up or near miss. For someone who slides into it,
## or when another accident sets this one off.
func strike_now(victim: Node3D) -> void:
	if phase in [Phase.ARMED, Phase.BUILDUP] and _is_alive(victim):
		_strike(victim)


# --- To fill in per accident ---

func _on_buildup(_victim: Node3D) -> void:
	pass


func _on_near_miss(_victim: Node3D) -> void:
	pass


func _on_strike(_victims: Array[Node3D]) -> void:
	pass


## False if the victim walked away in time.
func _in_reach(_victim: Node3D) -> bool:
	return true


## Everyone who gets hit. By default only whoever set it off.
func _find_victims(victim: Node3D) -> Array[Node3D]:
	return [victim]


# --- Internal ---

func _strike(victim: Node3D) -> void:
	_set_phase(Phase.STRIKE)
	var victims: Array[Node3D] = []
	for body in _find_victims(victim):
		if _is_alive(body):
			victims.append(body)
	_on_strike(victims)
	for body in victims:
		Health.of(body).take_damage(INF, cause)
	Events.accident_struck.emit(self, victims)
	_set_phase(Phase.DONE)


func _set_phase(new_phase: Phase) -> void:
	if phase != new_phase:
		phase = new_phase
		Events.accident_phase_changed.emit(self, phase)


## Untyped, because the victim may already have been freed.
func _is_alive(body: Variant) -> bool:
	return is_instance_valid(body) and Health.of(body) != null and not Health.of(body).is_dead
