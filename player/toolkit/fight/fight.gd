class_name Fight
extends Node
## Everything the player does with the mouse: stabbing, throwing, parrying and dodging.
## Consultant asks for `motion`, `facing` and `animate` every step, and passes blows
## on to `receive`.

## A blow from the player has landed, with what the victim made of it.
signal struck(victim: Person, result: Blow.Result)
## A blow landed on the clipboard. `is_returned`: bounced back.
signal parried(blow: Blow, is_returned: bool)

enum State { IDLE, STRIKE, AIM, THROW, BLOCK, DODGE, STAGGER }

const PENCILS := 3
## Holding this long is aiming instead of stabbing.
const HOLD_TIME := 0.25
const REACH := 1.3
const HALF_ANGLE := 30.0
## He does not step forward by himself further than this, and he comes this close.
const LUNGE := 0.4
const ARM := 0.92
const STAB_DAMAGE := 55.0
const SWAT_DAMAGE := 34.0
const SWAT_SURPRISE := 60.0
## Whoever is stabbed in the back or gets a pencil in his head is dead.
const DEADLY := 1000.0
## A guard who is already searching really has to be taken from behind.
const BACK_ANGLE := 100.0
const THROW_DELAY := 0.05
const THROW_ANGLE := 9.0
const PERFECT_TIME := 0.2
const BLOCK_ANGLE := 60.0
const BLOCK_LIMIT := 5
## Blows on the clipboard this quickly after each other add up.
const BLOCK_MEMORY := 2.5
const TIRED_TIME := 1.3
const DODGE_DISTANCE := 2.2
const DODGE_TIME := 0.35
const DODGE_SAFE := 0.22
const DODGE_COOLDOWN := 0.7
const FLINCH_TIME := 0.28
const STUMBLE_TIME := 0.75
const TURN_SPEED := 26.0
## This long after the last action it is still a fight, for the HUD.
const CALM_TIME := 4.0
const SUSPICIOUS_TIME := 0.35
const FINISHER := "res://people/ragdoll/finisher.gd"

var state := State.IDLE
var pencils: int = PENCILS
var aim := Aim.new()
## A loose object in his hand, instead of the pencil. Or null.
var weapon: ThrownItem
## It is in his jacket: nobody sees it, and he fights with his pencil.
var is_hidden: bool = false
## What he is swinging now; for the HUD and tests.
var tool: StringName = &"pencil"

var _time: float = 0.0
var _hit_time: float = 0.25
var _end_time: float = 0.5
var _tempo: float = 1.0
var _clip: StringName = &""
var _last_clip: StringName = &""
var _direction := Vector3.FORWARD
var _lunge: float = 0.0
var _has_hit: bool = false
var _wants_more: bool = false
## The mouse button was pressed inside the game and not yet released.
var _is_pressed: bool = false
var _press_time: float = 0.0
var _wants_block: bool = false
## Time since pressing, for bouncing back.
var _block_age: float = 0.0
var _block_hits: int = 0
var _block_memory: float = 0.0
var _tired_left: float = 0.0
var _cooldown_left: float = 0.0
var _knock: Vector3
var _calm_left: float = 0.0
var _suspicious_left: float = 0.0
var _is_announced: bool = false
var _is_playing: bool = false
var _roll_axis := Vector3.RIGHT
var _is_rolling: bool = false
var _assault := Assault.new()
var _swoosh := Swoosh.new()

@onready var _player: Consultant = get_parent()


func _ready() -> void:
	aim._player = _player
	add_child(aim)
	add_child(_assault)
	add_child(_swoosh)
	await _player.ready
	# Compute at once, otherwise the first blow stutters.
	FightClips.library(_player.look.appearance.model)


func _exit_tree() -> void:
	_stop_announcing()


# --- For the player himself ---

## Are his hands busy? Then he cannot sabotage.
func is_busy() -> bool:
	return state != State.IDLE


## Is there fighting, or was there just now?
func is_engaged() -> bool:
	return is_busy() or _calm_left > 0.0


func is_tired() -> bool:
	return _tired_left > 0.0


func can_fight() -> bool:
	return _player.is_active() and not _player.grip.is_dragging()


## Stops everything, for example when he has been arrested.
func cancel() -> void:
	_is_pressed = false
	_wants_block = false
	_wants_more = false
	_knock = Vector3.ZERO
	_enter(State.IDLE)
	_stop_announcing()
	aim.is_shown = false


## Flat velocity for this step. `current` is what he had, `wish` what the
## player asks with the keys, already in m/s.
func motion(current: Vector3, wish: Vector3, delta: float) -> Vector3:
	match state:
		State.STRIKE:
			if _time < _hit_time:
				return _direction * _lunge / _hit_time
			return current.move_toward(wish * 0.4, 14.0 * delta)
		State.AIM:
			return current.move_toward(wish * 0.45, _player.acceleration * delta)
		State.THROW:
			return current.move_toward(wish * 0.3, _player.acceleration * delta)
		State.BLOCK:
			return current.move_toward(wish * 0.5, _player.acceleration * delta) + _slide(delta)
		State.DODGE:
			var share := clampf(_time / DODGE_TIME, 0.0, 1.0)
			return _direction * DODGE_DISTANCE / DODGE_TIME * (1.5 - share)
		State.STAGGER:
			return _slide(delta)
	return current.move_toward(wish, _player.acceleration * delta)


## Where he should look, or zero: just in the walking direction.
func facing() -> Vector3:
	match state:
		State.STRIKE, State.THROW:
			return _direction
		State.AIM, State.BLOCK:
			return aim.direction()
	return Vector3.ZERO


## In these states walking does not determine the facing.
func holds_facing() -> bool:
	return state in [State.DODGE, State.STAGGER]


## Sets the body's movement. False: just walking or standing.
func animate(pace: float) -> bool:
	var walk := maxf(pace / CharacterLook.WALK_PACE, 0.6)
	match state:
		State.IDLE:
			if _is_playing:
				_is_playing = false
				FightClips.finish(_player.look)
			return false
		State.AIM:
			FightClips.play(_player.look, FightClips.AIM_WALK if pace > 0.2 else FightClips.AIM, 0.1, walk if pace > 0.2 else 1.0)
		State.BLOCK:
			FightClips.play(_player.look, FightClips.GUARD_WALK if pace > 0.2 else FightClips.GUARD, 0.08, walk if pace > 0.2 else 1.0)
		_:
			if _clip != &"":
				FightClips.play(_player.look, _clip, 0.05, _tempo)
				_clip = &""
	_is_playing = true
	return true


# --- Input ---

## Only what the clipboard and the menus do not catch themselves arrives here.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		press_attack()
	elif event.is_action_pressed("block"):
		press_block()
	elif event.is_action_pressed("dodge"):
		dodge()
	elif event.is_action_pressed("stash"):
		toggle_hidden()


func press_attack() -> void:
	if not can_fight():
		return
	_is_pressed = true
	_press_time = 0.0


func press_block() -> void:
	_wants_block = can_fight()
	_block_age = 0.0


## Release: short is stabbing, long is throwing.
func release_attack() -> void:
	if not _is_pressed:
		return
	_is_pressed = false
	if state == State.AIM:
		throw_pencil()
	elif _press_time < HOLD_TIME or not _has_throw() or state == State.STRIKE:
		strike()


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_tired_left = maxf(_tired_left - delta, 0.0)
	_calm_left = maxf(_calm_left - delta, 0.0)
	_block_memory -= delta
	if _block_memory <= 0.0:
		_block_hits = 0
	if not _player.is_active():
		return
	if not can_fight():
		if is_busy() or _is_pressed or _wants_block:
			cancel()
		return
	if _is_pressed:
		_press_time += delta
		if not Input.is_action_pressed("attack"):
			release_attack()
	if not Input.is_action_pressed("block"):
		_wants_block = false
	_time += delta
	_block_age += delta
	_step()
	aim.is_shown = _calm_left > 0.0 or state in [State.AIM, State.BLOCK]
	_step_announcing(delta)
	_show_pencil()


func _step() -> void:
	match state:
		State.IDLE:
			if _wants_block and not is_tired():
				_enter(State.BLOCK)
			elif _is_pressed and _press_time >= HOLD_TIME and _has_throw():
				_enter(State.AIM)
				_begin_announcing(_throw_tool())
		State.STRIKE:
			if not _has_hit and _time >= _hit_time:
				_has_hit = true
				_land_strike()
			if state == State.STRIKE and _time >= _end_time:
				_enter(State.IDLE)
				if _wants_more:
					strike()
		State.AIM:
			if _wants_block:
				_is_pressed = false
				_enter(State.BLOCK)
			else:
				_show_line()
		State.THROW:
			if not _has_hit and _time >= THROW_DELAY:
				_has_hit = true
				_let_fly()
			if _time >= _end_time:
				_enter(State.IDLE)
		State.BLOCK:
			if not _wants_block or is_tired():
				_enter(State.IDLE)
		State.DODGE:
			_tumble(clampf(_time / DODGE_TIME, 0.0, 1.0))
			if _time >= DODGE_TIME:
				_enter(State.IDLE)
				_cooldown_left = DODGE_COOLDOWN
		State.STAGGER:
			if _time >= _end_time:
				_enter(State.IDLE)


func _enter(next: State) -> void:
	if state == State.DODGE:
		_player.look.transform = Transform3D.IDENTITY
	if state == State.AIM:
		aim.hide_line()
	state = next
	_time = 0.0
	_has_hit = false
	if next != State.IDLE:
		_calm_left = CALM_TIME
		_player.pencil.cancel()


# --- Stabbing ---

## A swing with what he is holding: a loose object, the pencil, or the
## clipboard when the pencils have run out.
func strike() -> void:
	if state in [State.STRIKE, State.THROW]:
		_wants_more = _time > _end_time * 0.35 # if he keeps tapping, the next one follows by itself
		return
	if not can_fight() or state in [State.DODGE, State.STAGGER]:
		return
	tool = Weapon.id_of(weapon) if drawn() != null else &"pencil" if pencils > 0 else &"clipboard"
	var is_stab := tool != &"clipboard"
	var is_blunt := drawn() != null and not Weapon.is_blade(weapon)
	_enter(State.STRIKE)
	_wants_more = false
	_direction = aim.direction()
	_lunge = randf_range(0.2, 0.3)
	var target := _nearest_in(REACH + 0.3, HALF_ANGLE)
	if target != null:
		var offset := _flat(target.global_position - _player.global_position)
		if offset.length() > 0.1:
			_direction = offset.normalized()
		_lunge = clampf(offset.length() - ARM, 0.0, LUNGE)
	# Never exactly the same blow twice.
	_tempo = randf_range(0.9, 1.18) if is_stab else randf_range(0.92, 1.08)
	if is_blunt:
		_tempo *= 0.8
	_clip = _pick(FightClips.BLUNT if is_blunt else FightClips.STABS if is_stab else FightClips.SWATS)
	_hit_time = (FightClips.STAB_HIT if is_stab else FightClips.SWAT_HIT) / _tempo
	_end_time = _hit_time + (0.2 if is_stab else 0.32) / _tempo
	_begin_announcing(tool)
	Sfx.play(self, &"step", _player.global_position, -14.0, 2.4 if is_stab else 1.5)
	_swoosh.start(_hand.bind("Wrist.R" if is_stab else "Wrist.L"), _hit_time + 0.1, 0.035 if is_stab else 0.12)


func _land_strike() -> void:
	var victim := _nearest_in(REACH - LUNGE + 0.1, HALF_ANGLE + 15.0, _direction)
	if victim == null:
		_report_assault(null)
		return
	var is_armed := drawn() != null and tool == Weapon.id_of(weapon)
	var is_stab := tool == &"pencil" or is_armed and Weapon.is_blade(weapon)
	var hurt := Weapon.damage_of(weapon) if is_armed else STAB_DAMAGE if is_stab else SWAT_DAMAGE
	if is_armed and _is_surprised(victim):
		hurt = DEADLY
	elif _is_surprised(victim):
		hurt = DEADLY if is_stab else SWAT_SURPRISE
	var height := victim.look.bone_position("Chest").y + randf_range(-0.05, 0.25)
	var at := victim.global_position - _direction * 0.2
	at.y = height
	var blow := Blow.make(_player, tool, at, _direction.rotated(Vector3.UP, randf_range(-0.25, 0.25)), hurt)
	blow.force = randf_range(2.0, 3.2) if is_stab else randf_range(4.8, 6.2)
	var result := deliver(victim, blow)
	if result == Blow.Result.HIT:
		if is_stab:
			Sfx.play(self, &"squish", at, -5.0, randf_range(1.1, 1.4))
		else:
			Sfx.play(self, &"impact" if is_armed else &"clang", at, -4.0, 0.8 if not is_armed else 1.3)
		if is_armed and Weapon.wear(weapon):
			_break_weapon(at)
	elif result == Blow.Result.BLOCKED:
		Sfx.play(self, &"clang", at, -8.0, 1.4)
		_end_time += 0.15 # it glances off
	_report_assault(victim)


## Deals someone a blow, by hand or with a throw, and everything that goes with it.
## `stuck` stays in the victim if he dies of it.
func deliver(victim: Person, blow: Blow, stuck: Mesh = null) -> Blow.Result:
	# The finisher has to be ready before the body falls.
	if has_finisher() and _is_deadly(victim, blow):
		load(FINISHER).play(victim, _player, blow.kind, stuck)
	var result := victim.receive_blow(blow)
	struck.emit(victim, result)
	if result != Blow.Result.HIT:
		return result
	_calm_left = CALM_TIME
	var is_dead := victim.health.is_dead
	get_tree().call_group("camera_rig", "shake", 0.07 if is_dead else 0.035)
	if is_dead:
		get_tree().call_group("camera_rig", "punch", 0.07, 0.18)
	if blow.kind != &"clipboard" and not (is_dead and has_finisher()):
		Gore.spray(_player.get_parent(), blow.point, blow.direction, randf_range(0.25, 0.6))
	return result


static func has_finisher() -> bool:
	return ResourceLoader.exists(FINISHER)


## Does he not see it coming? A guard who is already hunting watches to the side too.
func _is_surprised(victim: Person) -> bool:
	if not Assault.is_unaware(victim, _player.global_position):
		return false
	var duty := Watcher.of(victim) as GuardDuty
	if duty == null or not duty.is_active() or victim.is_helpless():
		return true
	var offset := _flat(_player.global_position - victim.global_position)
	return rad_to_deg((-victim.global_basis.z).angle_to(offset)) > BACK_ANGLE


## Whoever is off balance gets the double blow from Person.
static func _is_deadly(victim: Person, blow: Blow) -> bool:
	var factor := 2.0 if victim.get(&"is_off_balance") else 1.0
	return blow.damage * factor >= victim.health.current


## Whoever stands most directly in front of him, within reach and not behind a wall.
func _nearest_in(reach: float, half_angle: float, toward: Vector3 = aim.direction()) -> Person:
	var best: Person = null
	var best_score := INF
	for someone: Person in get_tree().get_nodes_in_group("people"):
		if someone.health.is_dead or someone.is_hidden \
				or absf(someone.global_position.y - _player.global_position.y) > 1.0:
			continue
		var offset := _flat(someone.global_position - _player.global_position)
		var angle := rad_to_deg(toward.angle_to(offset)) if offset.length() > 0.1 else 0.0
		# From very close the angle counts less strictly: then he stands right against him.
		var allowed := half_angle * (1.6 if offset.length() < 0.6 else 1.0)
		var score := offset.length() + angle / 45.0
		if offset.length() <= reach and angle <= allowed and score < best_score \
				and not Reach.is_blocked(_player, someone.global_position):
			best = someone
			best_score = score
	return best


func _pick(clips: Array[StringName]) -> StringName:
	var choices := clips.filter(func(clip: StringName) -> bool: return clip != _last_clip)
	_last_clip = choices.pick_random()
	return _last_clip


# --- Loose objects ---

## Picks something up. Whatever he was already holding falls.
func take_weapon(item: ThrownItem) -> void:
	drop_weapon()
	weapon = item
	item.hold_by(_player)
	item.tree_exiting.connect(_forget_weapon.bind(item))


## The object in his hand, or null if it is in his jacket.
func drawn() -> ThrownItem:
	return null if is_hidden else weapon


## Is he visibly walking around with something that frightens people?
func shows_blade() -> bool:
	return drawn() != null and Weapon.is_blade(weapon)


## Puts the object away or takes it out again.
func toggle_hidden() -> void:
	if weapon == null or is_busy() or not _player.is_active():
		return
	if not is_hidden and not Weapon.can_hide(weapon):
		Sfx.play_ui(self, &"denied", -16.0)
		Speech.say(_player, Texts.one("CONSULTANT_TOO_BIG"), 1.6)
		return
	is_hidden = not is_hidden
	weapon.visible = not is_hidden
	Sfx.play(self, &"pickup", _player.global_position, -14.0, 0.8 if is_hidden else 1.1)


func drop_weapon() -> void:
	if weapon == null:
		return
	var item := weapon
	_forget_weapon(item)
	item.let_go()


func _forget_weapon(item: ThrownItem) -> void:
	if weapon == item:
		weapon = null
		is_hidden = false
		item.visible = true
		item.tree_exiting.disconnect(_forget_weapon.bind(item))


func _break_weapon(at: Vector3) -> void:
	Sfx.play(self, &"break", at, -6.0, 1.2)
	Debris.burst(_player.get_parent(), at, Color("cfcabb"), 7, true)
	weapon.queue_free()
	_forget_weapon(weapon)


## A thrown object hits someone. A knife sticks, the rest falls to the ground.
func land_item(item: ThrownItem, victim: Person, at: Vector3) -> void:
	var is_blade := Weapon.is_blade(item)
	var way := item.linear_velocity.normalized()
	var hurt := DEADLY if is_blade or _is_surprised(victim) else Weapon.THROW_DAMAGE
	var blow := Blow.make(_player, Weapon.id_of(item), at, way, hurt)
	blow.force = randf_range(2.8, 4.2)
	deliver(victim, blow, ThrownItem.mesh_of(item.kind) if is_blade else null)
	Sfx.play(self, &"squish" if is_blade else &"impact", at, -5.0, 1.2)
	item.linear_velocity = -way * 1.2 + Vector3.UP * 1.5
	if is_blade and victim.health.is_dead:
		item.queue_free()
	elif item.kind in [ThrownItem.Kind.MUG, ThrownItem.Kind.PLANT]:
		Sfx.play(self, &"break", at, -6.0, 1.2)
		Debris.burst(_player.get_parent(), at, Color("cfcabb"), 7, true)
		item.queue_free()


# --- Throwing ---

func _has_throw() -> bool:
	return drawn() != null or pencils > 0


func _throw_tool() -> StringName:
	return Weapon.id_of(weapon) if drawn() != null else &"thrown"


## Throws what he is holding, otherwise a pencil.
func throw_pencil() -> void:
	if not _has_throw() or not can_fight():
		return
	var direction := aim.direction()
	_enter(State.THROW)
	_direction = direction
	_tempo = randf_range(0.95, 1.15)
	_clip = FightClips.THROW
	_end_time = 0.4 / _tempo
	_begin_announcing(_throw_tool())


func _let_fly() -> void:
	var start := _throw_start()
	if drawn() != null:
		var item := weapon
		_forget_weapon(item)
		var target := _throw_target(_direction)
		var goal := target.look.bone_position("Chest") if target != null \
				else _player.global_position + _direction * 7.0 + Vector3.UP * 0.4
		item.global_position = start
		item.throw_by_player(goal, _player)
		_report_assault(null)
		return
	pencils -= 1
	ThrownPencil.launch(_player, start, _throw_velocity(start, _direction))
	Sfx.play(self, &"step", start, -8.0, 2.8)
	_report_assault(null)


## In front of his chest, and never on the other side of a wall.
func _throw_start() -> Vector3:
	return _player.global_position + Vector3.UP * 1.45


func _throw_velocity(start: Vector3, direction: Vector3) -> Vector3:
	var target := _throw_target(direction)
	if target != null:
		var goal := target.look.bone_position("Head") + Vector3.UP * 0.1
		# Whoever sees it coming moves: then the head is luck.
		if not Assault.is_unaware(target, _player.global_position):
			goal = goal.lerp(target.look.bone_position("Torso"), 0.75)
		return ThrownPencil.velocity_to(start, goal)
	return direction * ThrownPencil.SPEED + Vector3.UP * 0.8


## Whoever he points at, or whoever stands almost exactly in line.
func _throw_target(direction: Vector3) -> Person:
	var pointed := aim.person()
	if pointed != null and _flat(pointed.global_position - _player.global_position).length() < ThrownPencil.RANGE:
		return pointed
	return _nearest_in(ThrownPencil.RANGE, THROW_ANGLE, direction)


func _show_line() -> void:
	var start := _throw_start()
	var direction := aim.direction()
	aim.show_line(start + direction * 0.45, ThrownPencil.landing(_player, start, _throw_velocity(start, direction)))


# --- Parrying and taking blows ---

## What a blow does to the player. See Consultant.receive_blow.
func receive(blow: Blow) -> Blow.Result:
	_calm_left = CALM_TIME
	if state == State.DODGE and _time < DODGE_SAFE:
		return Blow.Result.DODGED
	if _player.fitness.is_shielded():
		return Blow.Result.IGNORED
	var is_covered := state == State.BLOCK and _comes_from_front(blow)
	if is_covered and not blow.is_heavy:
		_catch_on_clipboard(blow)
		return Blow.Result.BLOCKED
	_take(blow, 0.5 if is_covered else 1.0)
	return Blow.Result.HIT


func _comes_from_front(blow: Blow) -> bool:
	var from := -_flat(blow.direction)
	if from.length() < 0.1 and is_instance_valid(blow.source):
		from = _flat(blow.source.global_position - _player.global_position)
	return from.length() < 0.1 \
			or rad_to_deg((-_player.global_basis.z).angle_to(from)) <= BLOCK_ANGLE


func _catch_on_clipboard(blow: Blow) -> void:
	var at := _player.global_position - _player.global_basis.z * 0.45 + Vector3.UP * 1.35
	var is_returned := blow.kind == &"thrown" and _block_age <= PERFECT_TIME and is_instance_valid(blow.source)
	_knock = _flat(blow.direction) * blow.force * 0.35
	Flash.burst(self, at, Color(1.0, 0.86, 0.55), 1.6 if is_returned else 0.9, 1.6)
	_spark(at)
	_dent_clipboard()
	get_tree().call_group("camera_rig", "shake", 0.03)
	Sfx.play(self, &"clang", at, -6.0, 1.9 if is_returned else 1.4)
	if is_returned:
		_return_to_sender(blow, at)
	else:
		_block_hits += 1
		_block_memory = BLOCK_MEMORY
		if _block_hits >= BLOCK_LIMIT:
			_block_hits = 0
			_tired_left = TIRED_TIME
			_enter(State.IDLE)
			Sfx.play(self, &"denied", at, -14.0, 0.8)
	parried.emit(blow, is_returned)


## The thrower gets it back. `blow.source` becomes the player: that is how whoever
## threw sees that his object is gone.
func _return_to_sender(blow: Blow, at: Vector3) -> void:
	var thrower := blow.source
	blow.source = _player
	var goal := thrower.global_position + Vector3.UP * 1.3
	if thrower is Person:
		goal = (thrower as Person).look.bone_position("Chest")
	ThrownPencil.launch(_player, at, ThrownPencil.velocity_to(at, goal), true)


func _take(blow: Blow, share: float) -> void:
	_player.pencil.cancel()
	_player.grip.let_go()
	_is_pressed = false
	_enter(State.STAGGER)
	var is_stumbling := blow.is_heavy
	_clip = FightClips.STUMBLE if is_stumbling else _pick(FightClips.FLINCHES)
	_tempo = randf_range(0.9, 1.1)
	_end_time = (STUMBLE_TIME if is_stumbling else FLINCH_TIME) / _tempo
	_knock = _flat(blow.direction) * blow.force * (1.5 if is_stumbling else 1.0)
	_swoosh.stop()
	get_tree().call_group("camera_rig", "shake", 0.12 if is_stumbling else 0.07)
	Sfx.play(self, &"impact", _player.global_position + Vector3.UP, -6.0, 0.9 if is_stumbling else 1.2)
	_player.last_blow = blow
	_player.fitness.start_grace()
	_player.health.take_damage(blow.damage * share, blow.kind)


## Push from a blow, which dies out quickly.
func _slide(delta: float) -> Vector3:
	_knock = _knock.move_toward(Vector3.ZERO, 11.0 * delta)
	return _knock


func _spark(at: Vector3) -> void:
	var sparks := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.012, 0.05)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.85, 0.5)
	mesh.material = material
	sparks.mesh = mesh
	sparks.one_shot = true
	sparks.amount = randi_range(6, 11)
	sparks.explosiveness = 1.0
	sparks.lifetime = 0.25
	sparks.direction = -_player.global_basis.z + Vector3.UP * 0.4
	sparks.spread = 55.0
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 3.5
	sparks.particle_flag_align_y = true
	sparks.position = at
	sparks.finished.connect(sparks.queue_free)
	_player.get_parent().add_child(sparks)
	sparks.emitting = true


## The dents stay, until the board is full.
func _dent_clipboard() -> void:
	var board := _prop("Clipboard")
	if board == null or board.get_child_count() >= 12:
		return
	var box := board.get_aabb()
	var mesh := CylinderMesh.new()
	mesh.top_radius = randf_range(0.012, 0.024)
	mesh.bottom_radius = mesh.top_radius * 1.3
	mesh.height = 0.004
	mesh.radial_segments = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("3a2c22")
	mesh.material = material
	var dent := MeshInstance3D.new()
	dent.mesh = mesh
	dent.position = box.get_center() + Vector3(randf_range(-0.36, 0.36) * box.size.x, 0.0, randf_range(-0.36, 0.36) * box.size.z)
	dent.position.y = box.position.y + 0.006
	board.add_child(dent)


# --- Dodging ---

## A roll or a side jump in the walking direction; backwards when standing still.
func dodge() -> bool:
	if not can_fight() or state in [State.DODGE, State.STAGGER] or _cooldown_left > 0.0:
		return false
	var way := _player.steering()
	_direction = way.normalized() if way.length() > 0.1 else _player.global_basis.z
	_is_pressed = false
	_wants_more = false
	_swoosh.stop()
	_enter(State.DODGE)
	var local := _player.global_basis.inverse() * _direction
	_roll_axis = Vector3.UP.cross(local).normalized()
	# Straight ahead he usually rolls, sideways he usually jumps.
	_is_rolling = randf() < (0.8 if absf(local.x) < 0.7 else 0.35)
	_clip = FightClips.TUCK if _is_rolling else FightClips.HOP
	_tempo = 1.0
	Sfx.play(self, &"step", _player.global_position, -4.0, 0.7)
	return true


## Turns or tilts the whole body, `share` from 0 to 1.
func _tumble(share: float) -> void:
	var angle := smoothstep(0.0, 1.0, share) * TAU if _is_rolling else sin(share * PI) * 0.4
	var center := Vector3.UP * (0.55 if _is_rolling else 0.0)
	var turned := Basis(_roll_axis, angle)
	_player.look.transform = Transform3D(turned, center - turned * center)


# --- Witnesses ---

## Whoever is watching starts to suspect him now.
func _begin_announcing(with: StringName) -> void:
	_assault.tool = with
	_assault.victim = null
	_assault.global_position = _player.global_position
	_suspicious_left = SUSPICIOUS_TIME
	if not _is_announced:
		_is_announced = true
		Events.sabotage_started.emit(_assault, _player)


## The blow itself: whoever sees this knows enough at once.
func _report_assault(victim: Person) -> void:
	_assault.victim = victim
	_assault.global_position = _player.global_position
	Events.sabotage_performed.emit(_assault, _player)


func _step_announcing(delta: float) -> void:
	if not _is_announced or state in [State.STRIKE, State.AIM, State.THROW]:
		return
	_suspicious_left -= delta
	if _suspicious_left <= 0.0:
		_stop_announcing()


func _stop_announcing() -> void:
	if _is_announced:
		_is_announced = false
		Events.sabotage_stopped.emit(_assault, _player)


# --- Small stuff ---

## No pencil in his hand when they have run out, or when he just threw one.
func _show_pencil() -> void:
	var prop := _prop("Pencil")
	if prop != null and (drawn() != null or pencils == 0 or (state == State.THROW and _has_hit)):
		prop.visible = false
	elif prop != null and is_busy():
		prop.visible = true


func _prop(prop_name: String) -> MeshInstance3D:
	var holder := _player.look._skeleton.get_node_or_null(prop_name)
	return holder.get_child(0) as MeshInstance3D if holder != null else null


func _hand(bone: String) -> Vector3:
	return _player.look.bone_position(bone)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
