class_name CoffeeDose
extends Accident
## One cup in one person: smelling, shrugging, drinking, walking away, and
## only then the blow. Belongs to CoffeeAccident and goes along with the victim.
## Before the sip it can still be broken off, after that no longer.

## He has drunk it. From now on there is no way back.
signal swallowed(person: Person)

enum Stage { TASTING, WORKING, FINALE, OVER }

const HICCUP := preload("res://office/accidents/coffee/hiccup.wav")
const GURGLE := preload("res://office/accidents/coffee/gurgle.wav")
## First he stands looking at his cup, then he smells it.
const LOOK_TIME := 0.9
## At these parts of the waiting time he gets the hiccups.
const HICCUPS: Array[float] = [0.34, 0.6, 0.8, 0.94]
const HOP_TIME := 0.3
## This is how his belly swells, in jolts: moment and size.
const PUMPS: Array[Vector2] = [Vector2(0.2, 0.4), Vector2(0.8, 0.7), Vector2(1.35, 1.0)]
## This long at most does the finale wait for someone who has just fallen to the ground.
const MAX_WAIT := 4.0

var color := Color.GREEN
## Time between the sip and the swelling.
var delay: float = 6.0
var spot: Spot

var _person: Person
var _stage := Stage.TASTING
var _time: float = 0.0
var _hiccups: int = 0
var _pumps: int = 0
var _hop: float = 0.0
var _size: float = 0.0
var _gesture_started: bool = false
var _look: BloatedLook

@onready var _vapor: CPUParticles3D = $Vapor
@onready var _ears: Array[CPUParticles3D] = [$EarL, $EarR]
@onready var _flight: BalloonFlight = $Flight


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_vapor.color = color
	buildup_time = LOOK_TIME + CoffeeClips.SHRUG
	# After the people themselves, so everything stays exactly with him.
	process_physics_priority = 10


## Is he still at the machine, before the sip?
func is_tasting() -> bool:
	return _stage == Stage.TASTING


func is_working() -> bool:
	return _stage == Stage.WORKING or _stage == Stage.FINALE and phase != Phase.DONE


func trigger(victim: Node3D) -> void:
	_person = victim as Person
	global_position = victim.global_position
	super(victim)


## Nothing happens any more: he walked away, or already died of something else.
func cancel() -> void:
	if _stage == Stage.OVER or phase == Phase.STRIKE or phase == Phase.DONE:
		return
	_stage = Stage.OVER
	_vapor.emitting = false
	for ear in _ears:
		ear.emitting = false
	if is_instance_valid(_person):
		if _look != null:
			_look.stop()
		CoffeeClips.finish(_person.look, CoffeeClips.TASTE)
		_person.release_control(self)
	_set_phase(Phase.DONE)


static func play_at(from: Node3D, stream: AudioStream, at: Vector3, volume_db: float, pitch: float = 1.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch * randf_range(0.94, 1.06)
	speaker.unit_size = 9.0
	speaker.max_distance = 45.0
	speaker.finished.connect(speaker.queue_free)
	from.add_child(speaker)
	speaker.global_position = at
	speaker.play()


func _physics_process(delta: float) -> void:
	if _stage == Stage.OVER or _person == null:
		return
	if phase == Phase.STRIKE or phase == Phase.DONE:
		if is_instance_valid(_person):
			global_position = _person.global_position
		return
	if not _is_alive(_person):
		cancel()
		return
	global_position = _person.global_position
	_time += delta
	match _stage:
		Stage.TASTING:
			_taste()
		Stage.WORKING:
			_work(delta)
		Stage.FINALE:
			_swell(delta)


# --- Smelling, hesitating, drinking ---

func _taste() -> void:
	if not _in_reach(_person):
		cancel()
		return
	_vapor.emitting = true
	_vapor.global_position = _mug_place()
	if _time < LOOK_TIME:
		return
	if not _gesture_started:
		_gesture_started = true
		CoffeeClips.play(_person.look, CoffeeClips.TASTE, 0.2)
	if _time < LOOK_TIME + CoffeeClips.SIP:
		return
	_stage = Stage.WORKING
	_time = 0.0
	_look = BloatedLook.attach_to(_person.look, color)
	Sfx.play(self, &"slurp", _mouth(), 0.0)
	swallowed.emit(_person)


func _on_near_miss(_victim: Node3D) -> void:
	Sfx.play(self, &"question", _mouth(), -10.0)
	var tween := create_tween()
	tween.tween_interval(CoffeeClips.BLOW - CoffeeClips.SHRUG)
	tween.tween_callback(func() -> void:
		if is_tasting():
			$Blow.global_position = _mug_place()
			$Blow.restart())


func _in_reach(victim: Node3D) -> bool:
	return _stage != Stage.TASTING or spot == null \
			or spot.user() == victim and _person.look.action == CharacterLook.Action.DRINK


# --- On the way ---

func _work(delta: float) -> void:
	_carry()
	var progress := clampf(_time / delay, 0.0, 1.0)
	_look.tint = smoothstep(0.25, 1.0, progress) * 0.75
	_size = move_toward(_size, 0.12 if progress > HICCUPS[1] else 0.0, delta * 0.4)
	_look.amount = _size + 0.25 * _hop
	_steam(progress > HICCUPS[2])
	if _hiccups < HICCUPS.size() and progress >= HICCUPS[_hiccups]:
		_hiccup()
	_move_hop(delta)
	if _time < delay:
		return
	# If he has just fallen to the ground, or is sitting down, be patient for a moment.
	if (_person.look.is_busy() or _person.is_changing_seat()) and _time < delay + MAX_WAIT:
		return
	_stage = Stage.FINALE
	_time = 0.0
	_vapor.emitting = false
	buildup_time = CoffeeClips.BLOAT_TIME
	trigger(_person)


## Walks with his cup, which simply keeps steaming.
func _carry() -> void:
	var look := _person.look
	var walking := look.action == CharacterLook.Action.WALK
	if walking and not CoffeeClips.is_playing(look, CoffeeClips.CARRY):
		var pace := CoffeeClips.player_of(look).speed_scale
		CoffeeClips.play(look, CoffeeClips.CARRY, 0.2)
		CoffeeClips.player_of(look).speed_scale = pace
	if walking:
		look._mug.visible = true
	_vapor.emitting = walking or look.action == CharacterLook.Action.DRINK
	_vapor.global_position = _mug_place()


func _hiccup() -> void:
	Speech.say(_person, Texts.one("COFFEE_HICCUP_%d" % (_hiccups + 1)), 0.9)
	play_at(self, HICCUP, _mouth(), 0.0, 1.0 + 0.12 * _hiccups)
	$Bubbles.global_position = _mouth()
	$Bubbles.restart()
	_hiccups += 1
	_hop = 1.0


func _move_hop(delta: float) -> void:
	if _hop <= 0.0:
		return
	_hop = maxf(_hop - delta / HOP_TIME, 0.0)
	_person.look.position.y = 0.16 * sin(PI * _hop)


func _steam(on: bool) -> void:
	var head := _look.mouth()
	for i in _ears.size():
		var side := Vector3.LEFT if i == 0 else Vector3.RIGHT
		_ears[i].emitting = on
		_ears[i].global_transform = head.translated(head.basis * side * 0.13 + Vector3.UP * 0.02)


# --- Swelling up ---

func _on_buildup(_victim: Node3D) -> void:
	if _stage != Stage.FINALE:
		return
	if _person.take_control(self, 10):
		_person.act(CharacterLook.Action.IDLE) # if he is sitting, he stands up
	_person.look.position.y = 0.0
	CoffeeClips.play(_person.look, CoffeeClips.BLOAT, 0.15)
	Sfx.play(self, &"exclaim", _mouth(), -4.0)


func _swell(delta: float) -> void:
	if not CoffeeClips.is_playing(_person.look, CoffeeClips.BLOAT) and _time < buildup_time - 0.1:
		CoffeeClips.play(_person.look, CoffeeClips.BLOAT, 0.1)
		CoffeeClips.player_of(_person.look).seek(_time)
	if _pumps < PUMPS.size() and _time >= PUMPS[_pumps].x:
		_pumps += 1
		play_at(self, GURGLE, _mouth(), 2.0, 0.8 + 0.25 * _pumps)
		$Bubbles.global_position = _mouth()
		$Bubbles.restart()
		get_tree().call_group("camera_rig", "shake", 0.03 * _pumps)
	var goal := PUMPS[_pumps - 1].y if _pumps > 0 else 0.12
	_size = lerpf(_size, goal, 1.0 - exp(-14.0 * delta))
	_look.amount = _size + 0.05 * sin(_time * 45.0) * _size
	_look.tint = lerpf(0.75, 1.0, _time / buildup_time)
	_steam(true)


func _on_strike(victims: Array[Node3D]) -> void:
	_steam(false)
	_stage = Stage.FINALE
	if victims.is_empty():
		return
	_person = victims[0]
	if _look == null: # a hit right away, without a run-up
		_look = BloatedLook.attach_to(_person.look, color)
		swallowed.emit(_person)
	_person.take_control(self, 10)
	_flight.start(_person, _look)


# --- Helpers ---

func _mouth() -> Vector3:
	return _person.look.bone_position("Head") + Vector3.UP * 0.05


func _mug_place() -> Vector3:
	return _person.look.bone_position("Wrist.R") + Vector3.UP * 0.12 - _person.global_basis.z * 0.06
