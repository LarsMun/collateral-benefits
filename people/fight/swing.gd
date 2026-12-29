class_name Swing
extends RefCounted
## One swing at close range: wind-up, hit or miss. He turns along until just
## before the end; whoever steps aside or away after that is missed.

enum Outcome { PENDING, LANDED, BLOCKED, MISSED }

var kind: StringName = &"fist"
var damage: float = 34.0
var force: float = 2.5
var is_heavy: bool = false
var wind_up: float = 0.5
var reach: float = 1.5
## Half width of the path in which he hits.
var width: float = 0.75
## Part of the wind-up in which he still turns along.
var tracking: float = 0.6
var clip: StringName = StaffFightClips.PUNCH

var _person: Person
var _target: Node3D
var _elapsed: float = 0.0


func start(person: Person, target: Node3D) -> void:
	_person = person
	_target = target
	person.act(CharacterLook.Action.IDLE)
	person.pose(clip, StaffFightClips.HIT_TIME / wind_up)


func update(delta: float) -> Outcome:
	if not is_instance_valid(_target):
		return Outcome.MISSED
	_elapsed += delta
	if _elapsed < wind_up * tracking:
		var offset := _target.global_position - _person.global_position
		_person.face(atan2(-offset.x, -offset.z))
	elif _elapsed - delta < wind_up * tracking:
		_person.face(_person.rotation.y) # now the direction is fixed
	if _elapsed < wind_up:
		return Outcome.PENDING
	Sfx.play(_person, &"step", _person.global_position + Vector3.UP, -4.0, 0.6)
	return _strike()


func _strike() -> Outcome:
	var local := _person.global_basis.inverse() * (_target.global_position - _person.global_position)
	if -local.z > reach or local.z > 0.2 or absf(local.x) > width or absf(local.y) > 1.0:
		return Outcome.MISSED
	var at := _target.global_position + Vector3.UP * randf_range(1.15, 1.5)
	var blow := Blow.make(_person, kind, at, -_person.global_basis.z, damage)
	blow.force = force
	blow.is_heavy = is_heavy
	match _target.receive_blow(blow):
		Blow.Result.HIT:
			Sfx.play(_person, &"impact", at, -3.0, 0.8 if is_heavy else 1.2)
			return Outcome.LANDED
		Blow.Result.BLOCKED:
			return Outcome.BLOCKED
	return Outcome.MISSED
