class_name Pencil
extends Node
## The pencil: holding E sabotages, one press reassures a witness.
## Picks the nearest target itself; the HUD reads prompt, progress and focus.

const REACH := 1.4
const CALM_TEXT := "ACTION_CALM"
const TICK_TIME := 0.4
## This long after a completed action the movement may still play out.
const FOLLOW_TIME := 0.38

## What E does now, in the player's language, or empty.
var prompt: String = ""
## 0 to 1 during the work.
var progress: float = 0.0
## What the prompt belongs to, and what the player looks at during the work.
var focus: Vector3
## What he is busy with now, or null.
var current: Sabotage

## What else can be done at the same body, for the marks in the HUD.
var alternatives: Array[Sabotage] = []

var _worked: float = 0.0
var _follow_left: float = 0.0
var _tick_left: float = 0.0
## Every press of E counts once: after breaking off or completing he has to press again.
var _is_fresh_press: bool = false

@onready var _player: Consultant = get_parent()


func _exit_tree() -> void:
	cancel()


func is_working() -> bool:
	return current != null


## Did something just succeed?
func has_just_finished() -> bool:
	return _follow_left > 0.0


func cancel() -> void:
	prompt = ""
	alternatives.clear()
	_follow_left = 0.0
	_stop()


func _physics_process(delta: float) -> void:
	if not _player.is_active():
		return
	if Input.is_action_just_pressed("interact"):
		_is_fresh_press = true
	elif not Input.is_action_pressed("interact"):
		_is_fresh_press = false

	_follow_left -= delta
	if _player.fight.is_busy(): # his hands are full
		_is_fresh_press = false
		cancel()
		return
	if is_working():
		_work(delta)
	else:
		_choose()


func _choose() -> void:
	alternatives.clear()
	var witness := _nearest_witness()
	if witness != null:
		prompt = Texts.one(CALM_TEXT)
		focus = _place_of(witness)
		if _is_fresh_press:
			_is_fresh_press = false
			witness.call("calm", _player)
		return
	if _player.grip.is_dragging():
		_choose_while_dragging()
		return
	var sabotage := _nearest_sabotage()
	if sabotage == null:
		prompt = ""
		return
	prompt = Texts.one(sabotage.label)
	focus = sabotage.global_position
	var reason := sabotage.blocked_reason(_player)
	if not reason.is_empty():
		prompt = "%s: %s" % [prompt, reason]
		return
	if sabotage is PersonSabotage:
		alternatives = _others_like(sabotage)
	# Whoever is still walking starts as soon as he stands still and still holds E.
	if _is_fresh_press and (not _player.is_steering or _can_walk_during(sabotage)):
		_start(sabotage)


## With a body in hand he can only let go, or stash it.
func _choose_while_dragging() -> void:
	var place := _nearest_sabotage()
	if place is StashBody:
		prompt = Texts.one(place.label)
		focus = place.global_position
		if _is_fresh_press and not _player.is_steering:
			_start(place)
		return
	prompt = Texts.one(BodyGrip.RELEASE_TEXT)
	focus = _player.grip.feet_position() + Vector3.UP * 0.3
	if _is_fresh_press:
		_is_fresh_press = false
		_player.grip.let_go()


## Also just out of reach: that way you see where you need to go.
func _others_like(chosen: Sabotage) -> Array[Sabotage]:
	var result: Array[Sabotage] = []
	for other in chosen.get_parent().get_children():
		if other is PersonSabotage and other != chosen and other.icon != &"" and other.can_be_done_by(_player):
			result.append(other)
	return result


func _can_walk_during(sabotage: Sabotage) -> bool:
	return sabotage is PersonSabotage and (sabotage as PersonSabotage).while_moving


func _start(sabotage: Sabotage) -> void:
	_is_fresh_press = false
	current = sabotage
	current.tree_exiting.connect(_stop)
	_worked = 0.0
	_tick_left = 0.0
	Events.sabotage_started.emit(sabotage, _player)


func _work(delta: float) -> void:
	if not Input.is_action_pressed("interact") \
			or (_player.is_steering and not _can_walk_during(current)) or not _can_reach(current):
		_stop()
		return
	alternatives.clear()
	focus = current.global_position
	_worked += delta
	progress = clampf(_worked / maxf(current.work_time, 0.01), 0.0, 1.0)
	_tick_left -= delta
	if _tick_left <= 0.0 and current is not PersonSabotage:
		_tick_left = TICK_TIME
		Sfx.play(self, &"button", focus, -16.0, 1.5)
	if _worked >= current.work_time:
		if current is not PersonSabotage:
			Sfx.play(self, &"clang", focus, -14.0, 1.4)
		current.perform(_player)
		_follow_left = FOLLOW_TIME
		_stop()


## The only point where the work ends, so exactly one report.
func _stop() -> void:
	if current == null:
		return
	var sabotage := current
	current = null
	progress = 0.0
	sabotage.tree_exiting.disconnect(_stop)
	Events.sabotage_stopped.emit(sabotage, _player)


func _can_reach(sabotage: Sabotage) -> bool:
	return (sabotage.can_be_done_by(_player) or (sabotage != current and _is_only_blocked(sabotage))) \
			and Reach.flat_distance(_player.global_position, sabotage.global_position) <= REACH \
			and not Reach.is_blocked(_player, sabotage.global_position)


## Then the prompt shows what is still in the way, such as tools.
func _is_only_blocked(sabotage: Sabotage) -> bool:
	return sabotage.can_perform() and not sabotage.blocked_reason(_player).is_empty()


func _nearest_sabotage() -> Sabotage:
	var best: Sabotage = null
	var best_distance := INF
	for sabotage: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		var distance := Reach.flat_distance(_player.global_position, sabotage.global_position)
		if sabotage is PickUp or sabotage is NetworkLabel:
			distance += 0.3 # clutter does not go before work
		elif sabotage is ComputerSabotage and sabotage.can_be_done_by(_player):
			distance -= REACH # only possible briefly, so goes before the chair and the things
		elif sabotage is DeskCup and sabotage.is_delivery() and sabotage.can_be_done_by(_player):
			distance -= REACH # with coffee in hand that is what he comes for
		if distance < best_distance and _can_reach(sabotage):
			best = sabotage
			best_distance = distance
	return best


## The witness decides himself whether he is close enough.
func _nearest_witness() -> Node:
	var best: Node = null
	var best_distance := INF
	for witness in get_tree().get_nodes_in_group("witnesses"):
		if not witness.has_method("can_be_calmed_by") or not witness.has_method("calm"):
			continue
		var distance := Reach.flat_distance(_player.global_position, _place_of(witness))
		if distance < best_distance and witness.call("can_be_calmed_by", _player):
			best = witness
			best_distance = distance
	return best


## A witness can be the person himself, or a component hanging under him.
func _place_of(witness: Node) -> Vector3:
	var body := witness
	while body != null and body is not Person:
		body = body.get_parent()
	if body is Person:
		return body.global_position + Vector3.UP * 1.5
	return witness.global_position if witness is Node3D else _player.global_position
