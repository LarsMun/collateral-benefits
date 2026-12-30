class_name CoffeeDose
extends Accident
## One cup in one person: smelling, shrugging, drinking, walking away, and
## only then the blow: his bones dissolve and he folds up into a sack. Belongs to CoffeeAccident and goes along with the victim.
## Before the sip it can still be broken off, after that no longer.

## He has drunk it. From now on there is no way back.
signal swallowed(person: Person)

enum Stage { TASTING, WORKING, FINALE, COLLAPSED, OVER }

const HICCUP := preload("res://accidents/coffee/hiccup.wav")
## First he stands looking at his cup, then he smells it.
const LOOK_TIME := 0.9
## At these parts of the waiting time he gets the hiccups.
const HICCUPS: Array[float] = [0.34, 0.6, 0.8, 0.94]
const HOP_TIME := 0.3
## What is left of him: lying flat on the floor, or a heap where he knelt.
const FLAT := Vector3(1.18, 0.38, 1.12)
const HEAP := Vector3(1.3, 0.3, 1.3)
const SOLID := 5 # walls and furniture
## This long at most does the finale wait for someone who has just fallen to the ground.
const MAX_WAIT := 4.0

var color := Color.GREEN
## Time between the sip and the collapse.
var delay: float = 6.0
var spot: Spot

var _person: Person
var _stage := Stage.TASTING
var _time: float = 0.0
var _hiccups: int = 0
var _hop: float = 0.0
var _gesture_started: bool = false
var _look: BonelessLook
var _slump := CoffeeClips.SLUMP_L
## Time since his legs started to give way.
var _melt: float = 0.0
var _collapsed: bool = false
## Tempo of the slump; every victim his own.
var _pace: float = 1.0
## Dying just played DEAD; the slump comes back at the end of this frame.
var _replaying: bool = false
## Where the puddle is: where he collapsed, also if he is dragged away after.
var _bleed_at := Vector3.INF
## Puddle and stains, in world space, so they stay where they are.
var _mess: Node3D

## Blood with coffee in it, wet, so current from a broken computer runs through it.
var spill: Spill

@onready var _vapor: CPUParticles3D = $Vapor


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


## He lies there as a sack and the puddle is growing.
func is_collapsed() -> bool:
	return _collapsed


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
		if is_instance_valid(_person) and _stage == Stage.FINALE:
			global_position = _person.global_position
			_melt += delta
			_look.melt = _melt
			if not _replaying and (_melt * _pace >= CoffeeClips.SLUMP_LENGTH or not _still_slumping()):
				_collapse()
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
			_give_way(delta)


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
	_look = BonelessLook.attach_to(_person.look, color)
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
			or Person.using(spot) == victim and _person.look.action == CharacterLook.Action.DRINK


# --- On the way ---

func _work(delta: float) -> void:
	_carry()
	var progress := clampf(_time / delay, 0.0, 1.0)
	_look.tint = smoothstep(0.25, 1.0, progress) * 0.75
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
	buildup_time = CoffeeClips.SLUMP_TIME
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


# --- Giving way ---

func _on_buildup(_victim: Node3D) -> void:
	if _stage != Stage.FINALE:
		return
	if _person.take_control(self, 10):
		_person.act(CharacterLook.Action.IDLE) # if he is sitting, he stands up
	_person.look.position.y = 0.0
	# He turns a little, to where there is room to lie down.
	var yaw := _free_yaw()
	if not is_nan(yaw):
		_person.face(yaw)
	_start_slump()
	Sfx.play(self, &"question", _mouth(), -4.0, 0.8)


func _start_slump() -> void:
	choose_variation()
	_melt = 0.0
	_look.melt = 0.0
	CoffeeClips.play(_person.look, _slump, 0.15)
	CoffeeClips.player_of(_person.look).speed_scale = _pace


## Which leg goes first, and how fast. Returns [clip, tempo].
func choose_variation() -> Array:
	_slump = CoffeeClips.SLUMP_L if randf() < 0.5 else CoffeeClips.SLUMP_R
	_pace = randf_range(0.92, 1.08)
	return [_slump, _pace]


func _give_way(delta: float) -> void:
	_melt += delta
	_look.melt = _melt
	_look.tint = lerpf(0.75, 1.0, _time / buildup_time)
	if not CoffeeClips.is_playing(_person.look, _slump) and _melt < buildup_time - 0.1:
		_play_slump_at(_melt)


## Is the slump still what his body shows, also once it has played to the end?
## False if someone took the body, for example to drag it away.
func _still_slumping() -> bool:
	return CoffeeClips.is_assigned(_person.look, _slump)


func _play_slump_at(moment: float) -> void:
	_replaying = false
	if not is_instance_valid(_person):
		return
	CoffeeClips.play(_person.look, _slump, 0.1)
	var player := CoffeeClips.player_of(_person.look)
	player.speed_scale = _pace
	player.seek(minf(moment * _pace, CoffeeClips.SLUMP_LENGTH), true)


func _on_strike(victims: Array[Node3D]) -> void:
	if victims.is_empty():
		return
	_person = victims[0]
	if _look == null: # a hit right away, without a run-up
		_look = BonelessLook.attach_to(_person.look, color)
		swallowed.emit(_person)
	if _stage != Stage.FINALE:
		_stage = Stage.FINALE
		_start_slump()
	_person.take_control(self, 10)
	# Only after the blow, because dying sets a pose itself: he still hangs on his knees.
	_replaying = true
	_play_slump_at.call_deferred(_melt)


# --- The sack ---

## Everything gives at once: a flat sack of clothes and skin, with a wet sound.
func _collapse() -> void:
	_stage = Stage.COLLAPSED
	_collapsed = true
	var look := _person.look
	var lies := _still_slumping() and _has_room(_person.global_rotation.y)
	if lies:
		var player := CoffeeClips.player_of(look)
		player.speed_scale = 1.0
		player.play(&"dead", 0.12)
		player.seek(player.current_animation_length - 0.02, true)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(look, "scale", FLAT if lies else HEAP, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_look, "sack", 1.0, 0.2)
	_look.tint = 0.45
	var floor_at := _person.global_position
	Sfx.play(self, &"squish", floor_at, 4.0, 0.75)
	Sfx.play(self, &"slam", floor_at, -8.0, 0.6)
	get_tree().call_group("camera_rig", "shake", 0.12)
	$Blood.global_position = floor_at + Vector3.UP * 0.2
	$Blood.restart()
	# Underneath, slowly, a puddle of blood with some coffee in it.
	var bleed := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	bleed.tween_interval(0.25)
	bleed.tween_callback(_bleed.bind(0.35, true))
	bleed.tween_interval(1.4)
	bleed.tween_callback(_bleed.bind(0.55, false))
	bleed.tween_interval(1.6)
	bleed.tween_callback(_bleed.bind(0.72, false))


func _bleed(radius: float, first: bool) -> void:
	if not is_instance_valid(_person):
		return
	if _bleed_at == Vector3.INF:
		_bleed_at = _person.look.bone_position("Torso")
		_bleed_at.y = _person.global_position.y
	var middle := _bleed_at
	if _mess == null:
		_mess = Node3D.new()
		_mess.top_level = true
		add_child(_mess)
		_mess.global_transform = Transform3D.IDENTITY
	Gore.pool(_mess, middle, radius, 4 if first else 6)
	var off := Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2))
	Gore.pool(_mess, middle + off, radius * 0.45, 2, Gore.COFFEE)
	if first:
		spill = preload("res://accidents/shared/spill.tscn").instantiate()
		spill.radius = 0.8
		spill.flow_time = 3.5
		spill.color = Color(Gore.BLOOD.lerp(Gore.COFFEE, 0.3), 0.8)
		_mess.add_child(spill)
		spill.global_position = middle


## Turn for him to lie down in, as close as possible to how he stands. NAN: nowhere.
func _free_yaw() -> float:
	var now := _person.global_rotation.y
	for i in 8:
		var turn := now + (ceili(i / 2.0) * PI / 4.0) * (1.0 if i % 2 == 0 else -1.0)
		if _has_room(turn):
			return turn
	return NAN


## Is there room for his body on the floor at the end of DEAD, turned like this?
func _has_room(yaw: float) -> bool:
	var lying := OfficeClips.lying(_person.look.appearance.model)
	var along: Vector3 = lying["head"] - lying["feet"]
	along.y = 0.0
	var middle: Vector3 = (lying["head"] + lying["feet"]) / 2.0
	middle.y = 0.25
	var box := BoxShape3D.new()
	box.size = Vector3(0.65, 0.35, along.length() + 0.3)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.UP, atan2(along.x, along.z))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = SOLID
	query.exclude = [_person.get_rid()]
	query.transform = Transform3D(turn, _person.global_position + Basis(Vector3.UP, yaw) * middle)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# --- Helpers ---

func _mouth() -> Vector3:
	return _person.look.bone_position("Head") + Vector3.UP * 0.05


func _mug_place() -> Vector3:
	return _person.look.bone_position("Wrist.R") + Vector3.UP * 0.12 - _person.global_basis.z * 0.06
