class_name CopierAccident
extends Accident
## Bridged feed: the machine takes in everything in front of it. Put this
## scene as a child of a Copier. Whoever stands copying on the Spot in front of it is
## first almost and then completely fed in, and comes out again double-sided.


## Outer dimensions of the machine on the floor, x and z.
const FOOTPRINT := Rect2(-1.3, -0.5, 2.62, 1.1)
const SLIP_REACH := 1.0
const SPOT_DISTANCE := 2.5
## Whoever is waiting for his print may stand a bit further away, if someone is in the way.
const WAITING_DISTANCE := 1.4
const STANDING_HIPS := Vector3(0, 0.9, 0.03)
## Upside down in the lid, legs a bit forward.
const DIVE_TILT := -166.0
const DIVE_HIPS := Vector3(-0.12, 1.36, 0.02)
const FLIGHT := 0.42
## With every bite he sinks a bit further in.
const GULPS: Array[float] = [1.05, 1.6, 2.1]
const GULP_DEPTH := 0.17
const SWALLOWED := 2.55
const COPYING := 3.5
const COPY_INTERVAL := 0.095
const STAPLE := 5.9
const JAM := 6.4
const FINISHED := 7.6

const BURP := preload("res://accidents/copier/burp.wav")

## The copy spot. Empty: the nearest one of kind COPIER.
@export var spot: Spot
## This long someone has to stand copying calmly before it begins.
@export var settle_time: float = 0.6

var _copier: Node3D
var _calm_left: float = 0.0
var _warning: int = 0
var _hunger_time: float = 0.0
## Who is stuck by his tie or sleeve right now.
var _caught: Person
var _gag: Tween
var _strap_color: Color
var _strap_bone: String
var _strap_is_stuck: bool = false
var _swallowing: Person
var _dive_time: float = 0.0
var _dive_from: Vector3
var _dive_yaw: float = 0.0
var _depth: float = 0.0
var _print: CopyPrint
var _is_live: bool = false
var _next_spark: float = 0.0
## Who the spot is taken for right now (see PrintOrder), or null. Nobody else is
## to blame then, so nothing happens to them either.
var _reserved_for: Person
var _spared: int = -1

@onready var machine: CopierMachine = $Machine
@onready var output: CopierOutput = $Output
@onready var _popup: AiPopup = $Popup
@onready var _cable: Reactive = $Cable
@onready var _strap: MeshInstance3D = $Strap
@onready var _blood: CPUParticles3D = $Blood


func _ready() -> void:
	_copier = get_parent() as Node3D
	if _copier == null or not _copier.has_node("Lid"):
		push_error("CopierAccident belongs in a Copier.")
		set_physics_process(false)
		return
	CopierClips.library(&"men")
	CopierClips.library(&"women")
	machine.setup(_copier)
	_calm_left = settle_time
	PeopleEvents.person_died.connect(_on_person_died)


func arm() -> void:
	super()
	if phase == Phase.ARMED:
		_calm_left = settle_time
		machine.set_armed(true)


func disarm() -> void:
	super()
	if phase == Phase.IDLE:
		_popup.dismiss()
		machine.set_armed(false)


func _physics_process(delta: float) -> void:
	_run_cable(delta)
	if is_instance_valid(_swallowing):
		_swallow(delta)
	if is_instance_valid(_caught):
		if _caught.controller != self or _caught.health.is_dead:
			_let_go() # something more urgent took him over
		else:
			_draw_strap()
	if phase == Phase.BUILDUP:
		_hunger_time += delta
		machine.hunger = clampf(0.35 + _hunger_time / buildup_time * 0.65, 0.0, 1.0)
	if phase in [Phase.ARMED, Phase.BUILDUP]:
		var slider := _find_slider()
		if slider:
			strike_now(slider)
			return
	if phase == Phase.ARMED:
		_wait_for_user(delta)


## Holds the copy spot for whoever comes to collect his print.
func reserve(person: Person) -> void:
	_reserved_for = person
	if spot == null:
		spot = _find_spot()
	if spot:
		spot.claim(person)


func unreserve() -> void:
	if spot and is_instance_valid(_reserved_for) and _reserved_for != _caught:
		spot.release(_reserved_for)
	_reserved_for = null
	if _spared >= 0:
		_near_misses_left = _spared
		_spared = -1


## Is someone else busy with it, or on the way to it?
func is_in_use() -> bool:
	if spot == null:
		spot = _find_spot()
	return phase != Phase.ARMED or _caught != null or spot == null or not spot.is_free()


## His paper jams and he reaches into it. This is the warning right away, so
## after this it does not go just right again.
func jam_for(person: Person) -> void:
	if _spared < 0:
		_spared = _near_misses_left
	_near_misses_left = 0
	trigger(person)


func _wait_for_user(delta: float) -> void:
	if _caught != null or _reserved_for != null:
		return
	if machine.hunger > 0.0:
		machine.calm() # he walked away in time
	var user := _user()
	if user == null:
		_calm_left = settle_time
		return
	_calm_left -= delta
	if _calm_left <= 0.0:
		_calm_left = settle_time
		trigger(user)


# --- Course of the accident ---

func _on_buildup(victim: Node3D) -> void:
	_hunger_time = 0.0
	if victim == _reserved_for:
		_popup.say(Texts.pick("COPIER_PRINT_JAM"), buildup_time + 0.4)
		Speech.say(_reserved_for, Texts.pick("PRINT_JAM_LINE"))
		return
	var warnings := Texts.all("COPIER_HUNGRY")
	_popup.say(warnings[_warning % warnings.size()], buildup_time + 0.4)
	_warning += 1


## His tie or sleeve is stuck. He yanks himself loose and gives the machine two taps.
func _on_near_miss(victim: Node3D) -> void:
	machine.hunger = 0.0
	var person := victim as Person
	if person == null or not person.take_control(self, 10):
		return
	_caught = person
	person.stop()
	person.face(_facing())
	if spot:
		spot.claim(person) # the routine let go of him
	var look := person.look
	var has_tie := look.appearance.wears_tie()
	_strap_bone = "Chest" if has_tie else "Wrist.R"
	_strap_color = look.appearance.tie_color if has_tie else look.appearance.top_color
	_strap_is_stuck = true
	(_strap.material_override as StandardMaterial3D).albedo_color = _strap_color
	CopierClips.play(look, CopierClips.TUG, 0.06)
	machine.chomp(70.0, 8.0, 12.0, -2.0)
	Sfx.play(self, &"exclaim", person.global_position + Vector3.UP * 1.4, -6.0)

	_gag = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gag.tween_property(look, "position", _step_closer(person), 0.12)
	for pull in CopierClips.PULLS:
		_at_time(_gag, pull, func() -> void:
			machine.shudder = 0.02
			machine.chomp(26.0, 8.0, 12.0, -10.0)
			machine.play(CopierMachine.SHEET, CopierMachine.MOUTH, -4.0, 0.6))
	_at_time(_gag, CopierClips.FREE, func() -> void:
		_strap_is_stuck = false
		_strap.visible = false
		machine.move_lid(62.0, 0.08)
		Sfx.play(self, &"shot", to_global(CopierMachine.MOUTH), -10.0, 1.8))
	for slap in CopierClips.SLAPS:
		_at_time(_gag, slap, func() -> void:
			machine.shudder = 0.03
			machine.chomp(50.0, 0.0, 4.0, 0.0)
			get_tree().call_group("camera_rig", "shake", 0.05))
	_at_time(_gag, CopierClips.SLAPS[1] + 0.1, func() -> void:
		_popup.say(Texts.one("COPIER_NEAR_MISS"), 2.0)
		Sfx.play(self, &"button", to_global(CopierMachine.MOUTH), -6.0))
	_gag.parallel().tween_property(look, "position", Vector3.ZERO, 0.3).set_delay(CopierClips.SLAPS[1] + 0.15)
	_at_time(_gag, CopierClips.TUG_TIME, _let_go)


func _on_strike(victims: Array[Node3D]) -> void:
	_close_spot(victims)
	_let_go()
	var person := victims[0] as Person if not victims.is_empty() else null
	if person == null:
		return
	person.take_control(self, 10)
	_print = CopyPrint.of(person.look.appearance)
	add_child(_print)
	output.setup(machine, _print)
	# From here on every puddle at the machine is under current.
	_is_live = true
	_cable.add_trait(Traits.Type.POWERED)
	_popup.say(Texts.one("COPIER_STRIKE"), SWALLOWED)
	machine.hunger = 1.0
	machine.move_lid(95.0, 0.1)
	_watch()
	# Only after the blow, because dying sets a pose itself.
	_start_dive.call_deferred(person)

	var show := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_at_time(show, FLIGHT, _land_in_mouth)
	for gulp in GULPS:
		_at_time(show, gulp, _gulp)
	_at_time(show, SWALLOWED, _close_mouth)
	_at_time(show, SWALLOWED + 0.45, _burp)
	for i in CopierOutput.COPIES:
		_at_time(show, COPYING + i * COPY_INTERVAL, output.eject_copy)
	for i in 4:
		_at_time(show, COPYING - 0.1 + i * 0.5, machine.scan.bind(0.42))
	_at_time(show, COPYING, _popup.say.bind(Texts.one("COPIER_COPIES"), 2.2))
	_at_time(show, STAPLE, func() -> void:
		output.staple()
		_popup.say(Texts.one("COPIER_STAPLED"), 0.45)
		Gore.pool(self, CopierOutput.STACK + Vector3(0.1, 0.0, 0.25), 0.22, 7))
	_at_time(show, JAM, _jam)
	_at_time(show, FINISHED, _finish)


## Someone is copying, so not on the way and not next to it.
func _in_reach(victim: Node3D) -> bool:
	if victim != null and victim == _reserved_for:
		var person := _reserved_for
		return not person.is_walking and not person.is_slipping() \
				and Reach.flat_distance(person.global_position, spot.global_position) < WAITING_DISTANCE
	return victim != null and victim == _user()


# --- Who and where ---

func _user() -> Person:
	if spot == null:
		spot = _find_spot()
	return Person.using(spot) if spot else null


func _find_spot() -> Spot:
	var best: Spot = null
	var nearest := SPOT_DISTANCE
	for candidate in Spot.of_kind(get_tree(), Spot.Kind.COPIER):
		var distance := candidate.global_position.distance_to(global_position)
		if distance < nearest:
			nearest = distance
			best = candidate
	return best


func _find_slider() -> Person:
	for node in get_tree().get_nodes_in_group("people"):
		var person := node as Person
		if person and person.is_slipping() and _is_alive(person) \
				and distance_to(person.global_position) <= SLIP_REACH:
			return person
	return null


## Distance over the floor to the machine itself. Along the back does not count.
func distance_to(point: Vector3) -> float:
	var local := to_local(point)
	if absf(local.y) > 1.0 or local.z < FOOTPRINT.position.y:
		return INF
	var flat := Vector2(local.x, local.z)
	return flat.distance_to(flat.clamp(FOOTPRINT.position, FOOTPRINT.end))


## Out of order. The spot disappears from the routine; whoever was walking there or
## standing there lets go and picks something else himself.
func _close_spot(victims: Array[Node3D]) -> void:
	_copier.add_to_group("broken")
	if spot == null:
		spot = _find_spot()
	if spot == null:
		return
	spot.remove_from_group("spots")
	var others: Array[Person] = [_caught]
	if not spot.is_free():
		others.append(spot.occupant as Person)
	for other in others:
		if not is_instance_valid(other) or victims.has(other) or other.health.is_dead:
			continue
		if other.take_control(self, 10):
			if not other.is_walking:
				other.act(CharacterLook.Action.STARTLE)
			other.release_control(self)
	spot.occupant = null


# --- Almost-moment ---

func _let_go() -> void:
	if _gag:
		_gag.kill()
		_gag = null
	_strap.visible = false
	_strap_is_stuck = false
	var person := _caught
	_caught = null
	_calm_left = settle_time
	if phase == Phase.ARMED:
		machine.calm()
	if not is_instance_valid(person):
		return
	person.look.position = Vector3.ZERO
	if not person.health.is_dead:
		CopierClips.finish(person.look)
	if spot:
		spot.release(person)
	person.release_control(self)


## The spot is chosen generously; to pull he has to stand right in front of it.
func _step_closer(person: Person) -> Vector3:
	var goal := to_global(Vector3(-0.1, 0, 1.12))
	var offset := person.to_local(goal)
	offset.y = 0.0
	return offset.limit_length(0.5)


func _draw_strap() -> void:
	_strap.visible = _strap_is_stuck
	if not _strap_is_stuck:
		return
	var from := _caught.look.bone_position(_strap_bone)
	if _strap_bone == "Chest":
		from += Vector3.UP * 0.12 - _caught.global_basis.z * 0.12
	var to := to_global(CopierMachine.MOUTH + Vector3(0.05, 0.02, 0.25))
	var along := to - from
	if along.length() < 0.05:
		return
	_strap.global_transform = Transform3D(Basis.looking_at(along), (from + to) / 2.0) \
			.scaled_local(Vector3(0.09, 0.02, along.length()))


# --- Blow ---

func _start_dive(person: Person) -> void:
	if not is_instance_valid(person):
		return
	_swallowing = person
	_dive_time = 0.0
	_depth = 0.0
	_dive_from = to_local(person.look.global_transform * STANDING_HIPS)
	var facing := global_basis.inverse() * -person.global_basis.z
	_dive_yaw = atan2(-facing.x, -facing.z)
	CopierClips.play(person.look, CopierClips.KICK, 0.12)
	Sfx.play(self, &"scream", person.global_position, -2.0, 1.1)
	machine.play(CopierMachine.SHEET, CopierMachine.MOUTH, 6.0, 0.4)


## First into the lid in an arc, then down bite by bite.
func _swallow(delta: float) -> void:
	_dive_time += delta
	var weight := minf(_dive_time / FLIGHT, 1.0)
	var eased := smoothstep(0.0, 1.0, weight)
	var control := Vector3(DIVE_HIPS.x, 2.0, 0.7)
	var hips := _dive_from.lerp(control, eased).lerp(control.lerp(DIVE_HIPS, eased), eased)
	var tilt := lerpf(0.0, DIVE_TILT, eased)
	if weight >= 1.0:
		hips.y -= _depth
		tilt += 5.0 * sin(_dive_time * 17.0)
		hips.x += 0.025 * sin(_dive_time * 23.0)
	var turn := Basis(Vector3.UP, _dive_yaw * (1.0 - eased)) * Basis(Vector3.RIGHT, deg_to_rad(tilt))
	_swallowing.look.global_transform = global_transform * Transform3D(turn, hips - turn * STANDING_HIPS)


func _land_in_mouth() -> void:
	machine.hunger = 0.0
	machine.shudder = 0.035
	machine.chomp(95.0, 52.0, 72.0, 2.0)
	machine.scan(0.5)
	Sfx.play(self, &"impact", to_global(CopierMachine.MOUTH), 2.0)
	_shake(0.16)


func _gulp() -> void:
	machine.shudder = 0.03
	machine.chomp(88.0, 48.0, 70.0, 0.0)
	machine.scan(0.42)
	Sfx.play(self, &"slurp", to_global(CopierMachine.MOUTH), 0.0, 0.7)
	_spray(CopierMachine.MOUTH + Vector3(0, 0.08, 0.2), 0.45)
	_shake(0.08)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "_depth", _depth + GULP_DEPTH, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _depth > GULP_DEPTH * 1.5: # last bite: inside in one go
		tween.tween_interval(0.1)
		tween.tween_property(self, "_depth", 1.35, 0.2).set_ease(Tween.EASE_IN)


func _close_mouth() -> void:
	machine.chomp(80.0, 0.0, 0.0, 4.0)
	machine.shudder = 0.05
	Sfx.play(self, &"squish", to_global(CopierMachine.MOUTH), 4.0)
	Sfx.play(self, &"grind", to_global(CopierMachine.MOUTH), -6.0)
	_spray(CopierMachine.MOUTH + Vector3(0, 0.05, 0.35), 1.0)
	_shake(0.25)
	_is_live = false
	_cable.remove_trait(Traits.Type.POWERED)
	_print.freeze()
	_move_body_to_stack()


## There is no body any more. The person keeps existing at the spot of the stack,
## so whoever comes by gets a fright from it. Only "Rig" is turned off: "Look" itself is
## turned on and off by RoomView.
func _move_body_to_stack() -> void:
	var person := _swallowing
	_swallowing = null
	if not is_instance_valid(person):
		return
	(person.look.get_node("Rig") as Node3D).visible = false
	person.look.transform = Transform3D.IDENTITY
	person.global_position = to_global(CopierOutput.STACK)
	person.reset_physics_interpolation()


func _burp() -> void:
	machine.play(BURP, CopierMachine.MOUTH, 3.0)
	machine.shudder = 0.02
	machine.chomp(16.0, 2.0, 0.0, -12.0)


func _jam() -> void:
	machine.jam()
	output.jam_original()
	_popup.say(Texts.one("COPIER_JAM"), 6.0)


func _finish() -> void:
	Gore.pool(self, Vector3(CopierOutput.SLOT.x - 0.32, 0.0, 0.05), 0.32, 9)


## Keep the machine in view as long as something comes out of it, even when the victim
## himself is no longer there. Only if the player sees it.
func _watch() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var point := to_global(Vector3(-0.5, 0, 0.7))
	if Room.at(get_tree(), player.global_position) == Room.at(get_tree(), point) \
			or player.global_position.distance_to(point) < 9.0:
		get_tree().call_group("camera_rig", "watch", point, FINISHED + 0.8)
		get_tree().call_group("room_view", "reveal", point, FINISHED + 0.8)


# --- Current ---

func _run_cable(delta: float) -> void:
	_next_spark -= delta
	if not _is_live or _next_spark > 0.0:
		return
	_next_spark = 0.09
	for other in _cable.neighbours():
		if other.is_conductor():
			var plug := to_global(Vector3(1.05, 0.04, 0.32))
			var wet := other.global_position + Vector3(randf_range(-0.3, 0.3), 0.05, randf_range(-0.3, 0.3))
			SparkArc.burst(self, plug, wet, 0.03)
			Flash.burst(self, wet + Vector3.UP * 0.4, SparkArc.COLOR, 4.0, 3.0)
			return


## Someone was standing in the puddle that just came under current.
func _on_person_died(person: Person, death_cause: StringName) -> void:
	if not _is_live or death_cause != Spill.CAUSE or distance_to(person.global_position) > 4.0:
		return
	_electrocute.call_deferred(person)


func _electrocute(person: Person) -> void:
	if not is_instance_valid(person):
		return
	var effect := ElectrocutedLook.start(self, person.look, person.global_position)
	var stands := person.look.action == CharacterLook.Action.DEAD and not person.is_seated
	if stands:
		ShockClips.play(person.look, ShockClips.STANDING, 0.03)
	var tween := effect.create_tween()
	tween.tween_interval(ShockClips.STANDING_TIME - 0.05)
	tween.tween_callback(effect.burn_out)
	if stands:
		tween.tween_callback(func() -> void: ShockClips.finish(person.look, ShockClips.STANDING))


# --- Helpers ---

func _facing() -> float:
	return global_rotation.y


func _shake(amount: float) -> void:
	get_tree().call_group("camera_rig", "shake", amount)


func _at_time(tween: Tween, time: float, action: Callable) -> void:
	tween.parallel().tween_callback(action).set_delay(time)


func _spray(at: Vector3, amount: float) -> void:
	var copy: CPUParticles3D = _blood.duplicate()
	copy.amount = maxi(roundi(_blood.amount * amount), 1)
	copy.position = at
	copy.finished.connect(copy.queue_free)
	add_child(copy)
	copy.emitting = true
