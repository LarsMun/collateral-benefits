class_name Reinforcements
extends Node
## Na een alarm komt er na 20 tot 30 seconden een extra bewaker uit de lift, tot
## er drie rondlopen. Is het alarm dan al voorbij, dan blijft hij beneden, tenzij
## er helemaal geen bewaking meer is. Hij weet niet meer dan zijn collega's. Hij is geen personeel (groep "backup").

signal arrived(guard: Person)

const MAX_GUARDS := 3
const DELAY := Vector2(20.0, 30.0)
const LIFT := ^"Floor/Corridor/Furniture/Lift"

var _left: float = 0.0
## Waar het om gaat, en of iemand weet wie het deed.
var _last_seen: Vector3
var _knows: bool = false


func _ready() -> void:
	Events.alarm_raised.connect(_on_alarm_raised)


func is_coming() -> bool:
	return _left > 0.0


func _on_alarm_raised(reporter: Person) -> void:
	var source := Watcher.of(reporter) if reporter != null else null
	var player := Fighter.threat(get_tree())
	if source != null:
		_last_seen = source.seen_at
	elif player != null:
		_last_seen = player.global_position
	_knows = source == null or source.knows_culprit
	if not is_coming() and guards().size() < MAX_GUARDS:
		_left = randf_range(DELAY.x, DELAY.y)


## Alle bewakers die nog kunnen lopen.
func guards() -> Array[Person]:
	var result: Array[Person] = []
	for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
		if not duty.person.is_helpless():
			result.append(duty.person)
	return result


func _physics_process(delta: float) -> void:
	if _left <= 0.0:
		return
	var player := Fighter.threat(get_tree())
	for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
		if duty.is_active() and (duty.knows_culprit or not _knows):
			_last_seen = duty._last_seen
			_knows = duty.knows_culprit
	_left -= delta
	if _left > 0.0 or player == null:
		return
	var here := guards()
	if here.size() < MAX_GUARDS and (here.is_empty() or GuardDuty.any_active(get_tree())):
		_send()


func _send() -> void:
	var lifts := Spot.of_kind(get_tree(), Spot.Kind.LIFT)
	if lifts.is_empty():
		return
	var profile := StaffProfile.new()
	profile.job = StaffProfile.Job.GUARD
	profile.title = Texts.one(StaffNames.GUARD_TITLE)
	profile.display_name = Texts.pick("BACKUP_NAME")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	profile.appearance = Appearance.random(rng, Appearance.Role.GUARD)
	var guard: Person = StaffSpawner.PERSON.instantiate()
	guard.profile = profile
	guard.display_name = profile.display_name
	guard.appearance = profile.appearance
	guard.walk_speed = randf_range(1.5, 1.7)
	guard.add_to_group("backup")
	profile.person = guard
	var spot := lifts[0]
	guard.position = spot.global_position + Vector3.FORWARD * 0.95
	guard.rotation.y = PI
	get_parent().add_child(guard)
	var routine := Routine.new()
	routine.name = "Routine"
	guard.add_child(routine)
	routine.plan([Routine.PATROL])
	guard.shift_to(spot.global_position)
	_open_lift()
	arrived.emit(guard)
	var duty := Watcher.of(guard) as GuardDuty
	if duty != null:
		duty.send_to(_last_seen, _knows)
	Speech.say(guard, Texts.pick("BACKUP_ARRIVES"))


func _open_lift() -> void:
	var lift := get_parent().get_parent().get_node_or_null(LIFT) as Node3D
	if lift == null:
		return
	Sfx.play(self, &"door", lift.global_position, -4.0)
	for door: Node3D in [lift.get_node("DoorLeft"), lift.get_node("DoorRight")]:
		var closed := 0.49 * signf(door.position.x)
		var tween := door.create_tween()
		tween.tween_property(door, "position:x", closed * 2.1, 0.35)
		tween.tween_property(door, "position:x", closed, 0.6).set_delay(1.8)
