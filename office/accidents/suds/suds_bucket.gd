class_name SudsBucket
extends Node3D
## De emmer sop van de schoonmaker. Zet deze scène als kind in een Bucket. De
## schoonmaker trekt de emmer achter zich aan op zijn ronde. De speler kan hem
## overal omstoten, of meenemen en elders uitgieten; het sop loopt weg in zijn
## kijkrichting. De schoonmaker zet er een bord bij, komt later mopperend dweilen,
## zet de emmer rechtop en haalt nieuw sop.

enum State { FULL, TIPPED, EMPTY, CARRIED }
## Wat er van de schoonmaker verlangd wordt buiten zijn gewone ronde om.
enum Chore { NONE, FETCH, MOP, LIFT, FILL, SIGN }

## Steeds bozer, elke keer dat hij moet dweilen.
const COMPLAINTS: Array[String] = ["BUCKET_COMPLAINT_A", "BUCKET_COMPLAINT_B", "BUCKET_COMPLAINT_C", "BUCKET_COMPLAINT_D"]
const SPLASH := preload("res://office/accidents/suds/splash.wav")

## Voorrang boven het dagritme, maar onder ongevallen en schrikken.
const PRIORITY := 5
## Zo ver rolt de emmer achter hem aan.
const LEASH := 0.8
## Tot hier kan hij de steel pakken.
const GRAB_REACH := 1.5
const SIGHT := 9.0
const MOP_TIME := 5.0
const FILL_TIME := 2.5
const FALL_TIME := 0.32
const LIFT_TIME := 0.5
## Net zo scheef dat hij op zijn wand ligt.
const FALLEN_ANGLE := deg_to_rad(79.0)
const FOOT := 0.15
## Hoe de steel in de emmer staat.
const MOP_LEAN := Vector3(-0.1, 1.33, -0.16)
const STUCK_TIME := 3.0
const MAX_CHORE_TIME := 45.0
## Zo ver voor het losse raam krijgt hij een extra stop.
const WINDOW_DISTANCE := 2.75
const ITEM := &"suds_bucket"
## Zo snel na het omgaan pakt hij zijn bord.
const SIGN_TIME := 5.0
## Staat het bord er, dan vindt hij het zo lang wel goed.
const SIGN_REST := 45.0
## Met een bord erbij blijft het sop lang genoeg liggen om het weer weg te halen.
const SIGN_LIFETIME := 150.0
## Van handpalm tot bodem, als de speler hem draagt.
const HANG := 0.52
## Zo ver opzij, vrij van zijn been.
const ASIDE := 0.13
## Zonder schoonmaker staat er na deze tijd een nieuwe emmer, buiten beeld.
const REPLACE_TIME := 30.0

## Zo lang duurt het voordat hij merkt dat de emmer om is.
@export var notice_time: float = 25.0
## Laat hem ook bij het losse raam dweilen, als het er is.
@export var visits_loose_window: bool = true

var state := State.FULL
var chore := Chore.NONE
var cleaner: Person
var puddle: SudsPuddle
## Hoe vaak hij dit al heeft moeten opruimen.
var times_cleaned: int = 0
## Het waarschuwingsbord, of null in een level zonder.
var board: FloorSign
## Wie de emmer nu draagt, of null.
var holder: Node3D
## Heeft de speler deze ronde al sop op de vloer gekregen?
var has_spilled: bool = false

var _home: Vector3
var _since_tip: float = 0.0
var _has_complained: bool = false
var _work: float = 0.0
var _chore_time: float = 0.0
var _still_time: float = 0.0
var _last_place: Vector3
var _is_moving: bool = false
var _is_pulled: bool = false
var _tween: Tween
var _hand_mop: MeshInstance3D
## Wanneer het bord erbij stond, op de klok van _since_tip, of -1.
var _signed_at: float = -1.0
var _misses_sign: bool = false
var _carried_time: float = 0.0

@onready var _bucket: Node3D = get_parent()
@onready var _mop: Node3D = _bucket.get_node("Mop")
@onready var _suds: Node3D = _bucket.get_node("Suds")
@onready var _mop_rest: Transform3D = _mop.transform
@onready var _sabotage: Sabotage = $Sabotage
@onready var _drops: CPUParticles3D = $Drops


func _ready() -> void:
	_home = _bucket.global_position
	Events.sabotage_performed.connect(_on_sabotage_performed)
	Events.staff_ready.connect(_on_staff_ready)
	_hand_mop = MeshInstance3D.new()
	_hand_mop.mesh = (_mop as MeshInstance3D).mesh
	_hand_mop.top_level = true
	_hand_mop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_hand_mop.visible = false
	add_child(_hand_mop)
	_find_cleaner()


func _physics_process(delta: float) -> void:
	if state == State.TIPPED:
		_since_tip += delta
	if not _has_cleaner():
		chore = Chore.NONE
		_is_pulled = false
		_replace_unseen()
		return
	_miss_bucket(delta)
	_do_chores(delta)
	_follow(delta)


func _process(delta: float) -> void:
	if state == State.CARRIED:
		_hang_from_hand()
	_show_mop(delta)
	if not _has_cleaner():
		return
	var look := cleaner.look
	if _is_mopping():
		# Een eenmalige actie zou hem blijven ophouden; dweilen is doorlopend.
		if look.action != CharacterLook.Action.IDLE:
			look.play(CharacterLook.Action.IDLE)
		SudsClips.play(look, SudsClips.MOP)
	elif _is_pulled and look.action == CharacterLook.Action.WALK:
		SudsClips.play(look, SudsClips.PULL)
	else:
		SudsClips.finish(look, SudsClips.MOP)
		SudsClips.finish(look, SudsClips.PULL)


# --- De schoonmaker ---

func _on_staff_ready(_profiles: Array[StaffProfile]) -> void:
	_find_cleaner()


func _find_cleaner() -> void:
	cleaner = null
	for person: Person in get_tree().get_nodes_in_group("staff"):
		if person.profile != null and person.profile.job == StaffProfile.Job.CLEANER \
				and not person.health.is_dead:
			cleaner = person
			break
	if cleaner == null:
		return
	SudsClips.library(cleaner.look.appearance.model)
	if visits_loose_window:
		_add_window_stop()


## Het dagritme gaat langs elke CLEANING-plek. Eentje bij het losse raam maakt de
## emmer daar bruikbaar.
func _add_window_stop() -> void:
	var window := get_tree().root.find_child("LooseWindow", true, false) as Node3D
	if window == null or window.has_node("CleaningWindow"):
		return
	var spot := Spot.new()
	spot.name = "CleaningWindow"
	spot.kind = Spot.Kind.CLEANING
	spot.top_level = true
	window.add_child(spot)
	var inward := Vector3(window.global_basis.z.x, 0.0, window.global_basis.z.z).normalized()
	spot.global_position = Vector3(window.global_position.x, _home.y, window.global_position.z) \
			+ inward * WINDOW_DISTANCE
	spot.global_rotation = Vector3(0.0, atan2(inward.x, inward.z), 0.0)


func _has_cleaner() -> bool:
	return is_instance_valid(cleaner) and not cleaner.health.is_dead


## Doet hij nu gewoon zijn eigen ding, of een klus voor ons?
func _is_calm() -> bool:
	return cleaner.controller == null or cleaner.controller == self or cleaner.controller is Routine


func _is_mopping() -> bool:
	if not _is_calm() or cleaner.is_walking or cleaner.is_slipping() \
			or cleaner.look.action not in [CharacterLook.Action.IDLE, CharacterLook.Action.INTERACT] \
			or cleaner.has_node("SlipShow"):
		return false
	if cleaner.controller == self:
		return chore == Chore.MOP and _work > 0.0
	var routine := cleaner.controller as Routine
	return routine != null and state == State.FULL and routine.activity == Routine.CLEAN \
			and routine.state == Routine.State.BUSY and _distance() < 2.0


func _distance() -> float:
	return _flat(cleaner.global_position - _bucket.global_position).length()


# --- Meerijden ---

## De emmer hangt als een karretje achter hem, en blijft zo op looproutes.
func _follow(delta: float) -> void:
	_is_pulled = state in [State.FULL, State.EMPTY] and _is_calm() and cleaner.is_walking \
			and not cleaner.is_slipping() and not cleaner.look.is_busy() \
			and chore != Chore.FETCH and _distance() < GRAB_REACH and not _is_tweening()
	if not _is_pulled:
		return
	_free_from_floor()
	var offset := _flat(_bucket.global_position - cleaner.global_position)
	if offset.length() < 0.05:
		offset = cleaner.global_basis.z
	if offset.dot(cleaner.velocity) > 0.0:
		offset = offset.rotated(Vector3.UP, 5.0 * delta) # hij loopt eromheen
	if offset.length() > LEASH or offset.dot(cleaner.velocity) > 0.0:
		var goal := cleaner.global_position + offset.normalized() * LEASH
		var place := _bucket.global_position.move_toward(goal, 4.0 * delta)
		_bucket.global_position = Vector3(place.x, _home.y, place.z)
	_bucket.global_rotation.y = lerp_angle(_bucket.global_rotation.y,
			atan2(offset.x, offset.z), 1.0 - exp(-6.0 * delta))


## Het blok zou iedereen in de weg staan: looproutes kennen de nieuwe plek niet.
func _free_from_floor() -> void:
	if _is_moving:
		return
	_is_moving = true
	var body := _bucket.get_node_or_null("Body") as CollisionObject3D
	if body != null:
		body.collision_layer = 0


## De steel wijst naar zijn hand als hij trekt; bij het dweilen heeft hij hem vast.
func _show_mop(delta: float) -> void:
	var in_hands := _has_cleaner() and _is_mopping()
	_hand_mop.visible = in_hands and cleaner.look.is_visible_in_tree()
	_mop.visible = not in_hands and state != State.CARRIED
	if in_hands:
		var upper := cleaner.look.bone_position("Wrist.R")
		var along := (cleaner.look.bone_position("Wrist.L") - upper).normalized()
		if along.y < -0.2:
			var floor_height := cleaner.global_position.y
			var foot := upper + along * ((upper.y - floor_height) / -along.y)
			_hand_mop.global_transform = Transform3D(_aim(upper - foot), foot - (upper - foot).normalized() * 0.02)
	if state in [State.TIPPED, State.CARRIED] or _is_tweening():
		return
	var goal := _mop_rest
	if _is_pulled:
		var hand := _bucket.get_global_transform_interpolated().affine_inverse() \
				* cleaner.look.bone_position("Wrist.R")
		goal.basis = _aim(hand - _mop_rest.origin)
	_mop.transform = _mop.transform.interpolate_with(goal, 1.0 - exp(-10.0 * delta))


## Draait de steel van zijn vaste stand naar een richting.
func _aim(direction: Vector3) -> Basis:
	return Basis(Quaternion(MOP_LEAN.normalized(), direction.normalized()))


# --- Klussen ---

func _do_chores(delta: float) -> void:
	if not _is_calm() or cleaner.is_slipping() or cleaner.look.action == CharacterLook.Action.SLIP \
			or cleaner.has_node("SlipShow"):
		if cleaner.controller != self:
			chore = Chore.NONE
		return
	var wanted := _next_chore()
	if wanted != chore:
		chore = wanted
		_work = 0.0
		_chore_time = 0.0
		_still_time = 0.0
		if chore == Chore.NONE:
			cleaner.stop()
			cleaner.release_control(self)
			return
		if not cleaner.take_control(self, PRIORITY):
			chore = Chore.NONE
			return
		cleaner.stop()
		if chore == Chore.FETCH or (chore == Chore.LIFT and _distance() > 4.0):
			Speech.say(cleaner, Texts.one("BUCKET_FETCH"), 2.2)
	if chore == Chore.NONE:
		return
	_chore_time += delta
	match chore:
		Chore.FETCH:
			_go(_bucket.global_position, GRAB_REACH * 0.7, delta)
		Chore.MOP:
			_complain()
			if _go(puddle.center(), puddle.radius * 0.65, delta):
				_work += delta
				_look_at(puddle.center())
				puddle.wipe(delta / MOP_TIME)
		Chore.SIGN:
			_bring_sign(delta)
		Chore.LIFT:
			if _go(_bucket.global_position, 0.9, delta):
				_complain()
				_look_at(_bucket.global_position)
				_work += delta
				if _work > 0.4 and not _is_tweening():
					_lift()
		Chore.FILL:
			if _go(_home, 1.1, delta):
				_fill(delta)


## Wat er nog moet gebeuren volgt uit hoe de emmer erbij staat. Zo gaat hij na
## elke onderbreking vanzelf verder waar hij was.
func _next_chore() -> Chore:
	if state == State.TIPPED:
		if _is_tweening():
			return chore
		if _needs_sign():
			return Chore.SIGN
		if _since_tip < maxf(notice_time, _signed_at + SIGN_REST if _signed_at >= 0.0 else 0.0):
			return Chore.NONE
		if is_instance_valid(puddle) and not puddle.is_queued_for_deletion() \
				and (chore == Chore.MOP or _sees(puddle.center())):
			return Chore.MOP
		return Chore.LIFT
	if state == State.EMPTY:
		return Chore.FILL
	if state == State.CARRIED:
		return Chore.NONE
	if _distance() > GRAB_REACH and (chore == Chore.FETCH or not _is_tweening()):
		return Chore.FETCH
	return Chore.NONE


## Er ligt sop, er staat nog geen bord bij en hij heeft er een.
func _needs_sign() -> bool:
	if board == null or _signed_at >= 0.0 or _since_tip < SIGN_TIME \
			or not is_instance_valid(puddle) or puddle.is_queued_for_deletion():
		return false
	if puddle.is_marked():
		_signed_at = _since_tip
		return false
	if board.is_done and not _misses_sign:
		_misses_sign = true
		Speech.say(cleaner, Texts.pick("SIGN_MISSING"), 2.4)
	return not board.is_done


## Eerst het bord halen waar het staat, dan naar de rand van de plas.
func _bring_sign(delta: float) -> void:
	if board.carrier != cleaner:
		if _go(board.global_position, 1.0, delta):
			board.pick_up(cleaner)
			_chore_time = 0.0
			_still_time = 0.0
		return
	var middle := puddle.center()
	if not _go(middle, puddle.radius + 0.5 if _sees(middle) else puddle.radius * 0.65, delta):
		return
	var offset := _flat(cleaner.global_position - middle).limit_length(puddle.radius * 0.8)
	_look_at(middle)
	cleaner.look.play(CharacterLook.Action.INTERACT)
	board.put_down(middle + offset, cleaner.global_position)
	_signed_at = _since_tip
	Speech.say(cleaner, Texts.pick("SIGN_PLACED"), 2.6)


func _sees(point: Vector3) -> bool:
	var offset := point - cleaner.global_position
	if _flat(offset).length() > SIGHT:
		return false
	var height := Vector3.UP * Watcher.EYE_HEIGHT
	var ray := PhysicsRayQueryParameters3D.create(
			cleaner.global_position + height, _flat(point) + height, Spill.WALL_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Loopt erheen. Waar als hij er is, of als het niet dichterbij lukt.
func _go(point: Vector3, reach: float, delta: float) -> bool:
	if _work > 0.0:
		return true
	if _flat(cleaner.global_position - point).length() <= reach or _chore_time > MAX_CHORE_TIME:
		if cleaner.is_walking:
			cleaner.stop()
		return true
	if cleaner.global_position.distance_to(_last_place) > 0.3:
		_last_place = cleaner.global_position
		_still_time = 0.0
	_still_time += delta
	if _still_time > STUCK_TIME:
		cleaner.shift_to(cleaner.nearest_walkable(cleaner.global_position))
		_still_time = 0.0
		_chore_time += 10.0
	elif not cleaner.is_walking and not cleaner.is_changing_seat():
		cleaner.walk_to(cleaner.nearest_walkable(point))
	return false


func _look_at(point: Vector3) -> void:
	var offset := point - cleaner.global_position
	cleaner.face(atan2(-offset.x, -offset.z))


## Eén keer per omgestoten emmer, en elke keer iets bozer.
func _complain() -> void:
	if _has_complained:
		return
	_has_complained = true
	var complaint := COMPLAINTS[mini(times_cleaned, COMPLAINTS.size() - 1)]
	times_cleaned += 1
	Speech.say(cleaner, Texts.pick(complaint), 3.2)


# --- Meenemen en uitgieten ---

## Trekt de schoonmaker hem nu achter zich aan?
func is_pulled() -> bool:
	return _is_pulled


## Zie TakeBucket.
func take(actor: Node3D) -> void:
	state = State.CARRIED
	holder = actor
	_carried_time = 0.0
	_sabotage.is_done = true # omstoten kan pas weer als hij opnieuw gevuld is
	Items.of(actor).add(ITEM)
	_free_from_floor()
	_bucket.add_to_group(Cutaway.CARRIED_GROUP)
	_bucket.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Sfx.play(self, &"clang", global_position, -14.0, 1.3)


## Zie PourSuds.
func pour_out(actor: Node3D) -> void:
	Items.of(actor).remove(ITEM)
	holder = null
	_bucket.remove_from_group(Cutaway.CARRIED_GROUP)
	var ahead := _flat(-actor.global_basis.z).normalized()
	var place := _flat(actor.global_position) + ahead * 0.6
	_bucket.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_bucket.global_transform = Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), place + Vector3.UP * _home.y)
	_bucket.reset_physics_interpolation()
	_tip(ahead)


func _hang_from_hand() -> void:
	if not is_instance_valid(holder) or not holder is Consultant:
		return
	var look := (holder as Consultant).look
	var hand := holder.global_transform.affine_inverse() * look.bone_position("Middle1.R")
	var place := holder.get_global_transform_interpolated()
	_bucket.global_transform = Transform3D(Basis(Vector3.UP, place.basis.get_euler().y + PI / 2.0),
			place * (hand + Vector3.RIGHT * ASIDE) + Vector3.DOWN * HANG)


## Pas na een tijdje mist hij hem.
func _miss_bucket(delta: float) -> void:
	if state != State.CARRIED:
		return
	var before := _carried_time
	_carried_time += delta
	if before < 6.0 and _carried_time >= 6.0 and _is_calm():
		Speech.say(cleaner, Texts.one("BUCKET_FETCH"), 2.2)


## De schoonmaker is er niet meer. Zodra het sop weg is en de speler niet kijkt,
## staat er toch weer een volle emmer: het contract loopt door.
func _replace_unseen() -> void:
	if state != State.TIPPED or _since_tip < REPLACE_TIME or is_instance_valid(puddle):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var here := OfficeRoom.at(get_tree(), player.global_position)
	if here == OfficeRoom.at(get_tree(), _bucket.global_position) or here == OfficeRoom.at(get_tree(), _home):
		return
	if _tween != null:
		_tween.kill()
	_bucket.global_transform = Transform3D(Basis.IDENTITY, _home)
	_bucket.reset_physics_interpolation()
	_mop.transform = _mop_rest
	_suds.scale = Vector3.ONE
	_suds.visible = true
	_become_full()


func _become_full() -> void:
	state = State.FULL
	_sabotage.restore()
	if board != null:
		board.return_home()


# --- Omstoten, rechtzetten en vullen ---

func _on_sabotage_performed(sabotage: Sabotage, actor: Node3D) -> void:
	if sabotage == _sabotage and state == State.FULL:
		var ahead := actor.global_basis if actor != null else _bucket.global_basis
		_tip(_flat(-ahead.z).normalized())


func _tip(direction: Vector3) -> void:
	state = State.TIPPED
	has_spilled = true
	_signed_at = -1.0
	_misses_sign = false
	_since_tip = 0.0
	_has_complained = false
	_suds.visible = false
	_play(SPLASH, 2.0)
	var pivot := _flat(_bucket.global_position) + Vector3.UP * _home.y + direction * FOOT
	var upright := _bucket.global_basis.orthonormalized()
	var axis := Vector3.UP.cross(direction).normalized()
	_restart_tween()
	_tween.tween_method(func(angle: float) -> void:
		var turn := Basis(axis, angle)
		_bucket.global_transform = Transform3D(turn * upright, pivot - turn * direction * FOOT),
		0.0, FALLEN_ANGLE, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	# Even nawiebelen op zijn zij.
	_tween.tween_method(func(left: float) -> void:
		_bucket.global_basis = Basis(direction, 0.35 * left * sin(left * 16.0)) * Basis(axis, FALLEN_ANGLE) * upright,
		1.0, 0.0, 0.6)
	# De steel valt plat naast de emmer in plaats van in de vloer.
	var flat_down := (Basis(axis, FALLEN_ANGLE) * upright).inverse()
	var mop_way := flat_down * (direction + Vector3.DOWN * 0.13).normalized()
	_tween.parallel().tween_property(_mop, "basis", _aim(mop_way), 0.3)

	puddle = SudsPuddle.pour(_bucket.get_parent(), _bucket.global_position + direction * 0.25, direction)
	if board != null:
		puddle.lifetime = SIGN_LIFETIME
	if _has_cleaner():
		puddle.immune = [cleaner]
	_drops.global_basis = Basis.looking_at(direction)
	_drops.restart()


func _lift() -> void:
	state = State.EMPTY
	if board != null and not board.is_at_home():
		board.pick_up(cleaner)
	Sfx.play(self, &"clang", global_position, -10.0, 1.2)
	var place := _flat(_bucket.global_position) + Vector3.UP * _home.y
	var ahead := _flat(_bucket.global_basis.z)
	var upright := Basis(Vector3.UP, atan2(ahead.x, ahead.z) if ahead.length() > 0.1 else 0.0)
	_restart_tween()
	_tween.tween_property(_bucket, "global_transform", Transform3D(upright, place), LIFT_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_mop, "transform", _mop_rest, LIFT_TIME)


func _fill(delta: float) -> void:
	if _work == 0.0:
		Sfx.play(self, &"slurp", global_position, -6.0, 0.7)
		_suds.visible = true
		cleaner.act(CharacterLook.Action.INTERACT)
	_work += delta
	_look_at(_bucket.global_position)
	var part := clampf(_work / FILL_TIME, 0.05, 1.0)
	_suds.scale = Vector3(1.0, part, 1.0)
	if part >= 1.0:
		_become_full()
		Speech.say(cleaner, Texts.pick("BUCKET_FILLED"), 2.2)


func _restart_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _is_tweening() -> bool:
	return _tween != null and _tween.is_running()


func _play(stream: AudioStream, volume_db: float) -> void:
	var speaker: AudioStreamPlayer3D = $Sound
	speaker.stream = stream
	speaker.volume_db = volume_db
	speaker.play()


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
