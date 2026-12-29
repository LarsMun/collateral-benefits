class_name BloodDuty
extends Node
## The cleaner cleans up blood that has been found, by himself or someone else.
## Grumbling, but he reports nothing: that is another department.

## Above his daily routine and a crowd, below an accident.
const PRIORITY := 8
const CHECK_INTERVAL := 1.0
const REACH := 1.0
## Everything within this radius goes at once.
const MOP_RADIUS := 1.1
const PATIENCE := 40.0

var stain: Stain

var _check_left: float = CHECK_INTERVAL
var _mop_left: float = 0.0
var _patience: float = 0.0
var _given_up: Dictionary[Stain, bool] = {}

@onready var person: Person = get_parent()


static func attach_to(cleaner: Person) -> BloodDuty:
	var duty := BloodDuty.new()
	duty.name = "BloodDuty"
	cleaner.add_child(duty)
	return duty


func _physics_process(delta: float) -> void:
	if person.is_helpless():
		stain = null
		return
	if stain == null:
		_check_left -= delta
		if _check_left <= 0.0:
			_check_left = CHECK_INTERVAL
			_look_for_work()
		return
	if person.controller != self:
		stain = null # again later
		return
	if not is_instance_valid(stain) or stain.is_queued_for_deletion():
		_let_go()
		return
	_patience -= delta
	if _mop_left > 0.0:
		_mop_left -= delta
		if not person.look.is_busy():
			person.act(CharacterLook.Action.INTERACT)
		if _mop_left <= 0.0:
			_wipe()
	elif Watcher._flat(stain.global_position - person.global_position).length() < REACH \
			or not person.is_walking and not person.is_changing_seat():
		if Watcher._flat(stain.global_position - person.global_position).length() > REACH + 1.2 or _patience <= 0.0:
			_given_up[stain] = true
			_let_go()
			return
		person.act(CharacterLook.Action.INTERACT)
		var offset := stain.global_position - person.global_position
		person.face(atan2(-offset.x, -offset.z))
		_mop_left = randf_range(3.0, 4.5) + stain.size * 2.0
		Speech.say(person, Texts.pick("CLEANER_BLOOD"), 3.0)


func _look_for_work() -> void:
	var watcher := Watcher.of(person)
	var best: Stain = null
	for other: Stain in get_tree().get_nodes_in_group("stains"):
		if _given_up.has(other) or other.is_queued_for_deletion():
			continue
		if not other.has_meta(&"found"):
			if watcher == null or not watcher._in_same_room(other) or not watcher.can_see(other):
				continue
			other.set_meta(&"found", true)
			if other.is_suspicious:
				Nerves.raise(get_tree(), 0.15)
		if best == null or _distance(other) < _distance(best):
			best = other
	if best == null or not person.take_control(self, PRIORITY):
		return
	stain = best
	_patience = PATIENCE
	_mop_left = 0.0
	person.walk_to(person.nearest_walkable(stain.global_position))


func _wipe() -> void:
	var center := stain.global_position
	Gore.wipe(get_tree(), center, MOP_RADIUS)
	for other: Stain in get_tree().get_nodes_in_group("stains"):
		if other.global_position.distance_to(center) <= MOP_RADIUS and (other == stain or other.has_meta(&"found")):
			other.visible = false
			other.remove_from_group("stains")
			other.queue_free()
	_let_go()


func _let_go() -> void:
	stain = null
	if person.controller == self:
		person.stop()
		person.act(CharacterLook.Action.IDLE)
		person.release_control(self)


func _distance(other: Node3D) -> float:
	return other.global_position.distance_to(person.global_position)
