class_name Pencil
extends Node
## Het potlood: E ingedrukt houden saboteert, één druk stelt een getuige gerust.
## Kiest zelf het dichtstbijzijnde doel; de HUD leest prompt, progress en focus.

const REACH := 1.4
const CALM_TEXT := "geruststellen"
const TICK_TIME := 0.4

## Wat E nu doet, of leeg.
var prompt: String = ""
## 0 tot 1 tijdens het werk.
var progress: float = 0.0
## Waar de prompt bij hoort, en waar de speler tijdens het werk naar kijkt.
var focus: Vector3
## Waar hij nu mee bezig is, of null.
var current: Sabotage

var _worked: float = 0.0
var _tick_left: float = 0.0
## Elke druk op E telt één keer: na afbreken of voltooien moet hij opnieuw.
var _is_fresh_press: bool = false

@onready var _player: Consultant = get_parent()


func _exit_tree() -> void:
	cancel()


func is_working() -> bool:
	return current != null


func cancel() -> void:
	prompt = ""
	_stop()


func _physics_process(delta: float) -> void:
	if not _player.is_active():
		return
	if Input.is_action_just_pressed("interact"):
		_is_fresh_press = true
	elif not Input.is_action_pressed("interact"):
		_is_fresh_press = false

	if is_working():
		_work(delta)
	else:
		_choose()


func _choose() -> void:
	var witness := _nearest_witness()
	if witness != null:
		prompt = CALM_TEXT
		focus = _place_of(witness)
		if _is_fresh_press:
			_is_fresh_press = false
			witness.call("calm", _player)
		return
	var sabotage := _nearest_sabotage()
	if sabotage == null:
		prompt = ""
		return
	prompt = sabotage.label
	focus = sabotage.global_position
	# Wie nog loopt, begint zodra hij stilstaat en E nog vasthoudt.
	if _is_fresh_press and not _player.is_steering:
		_start(sabotage)


func _start(sabotage: Sabotage) -> void:
	_is_fresh_press = false
	current = sabotage
	current.tree_exiting.connect(_stop)
	_worked = 0.0
	_tick_left = 0.0
	Events.sabotage_started.emit(sabotage, _player)


func _work(delta: float) -> void:
	if not Input.is_action_pressed("interact") or _player.is_steering or not _can_reach(current):
		_stop()
		return
	focus = current.global_position
	_worked += delta
	progress = clampf(_worked / maxf(current.work_time, 0.01), 0.0, 1.0)
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = TICK_TIME
		Sfx.play(self, &"button", focus, -16.0, 1.5)
	if _worked >= current.work_time:
		Sfx.play(self, &"clang", focus, -14.0, 1.4)
		current.perform(_player)
		_stop()


## Het enige punt waar het werk eindigt, dus precies één melding.
func _stop() -> void:
	if current == null:
		return
	var sabotage := current
	current = null
	progress = 0.0
	sabotage.tree_exiting.disconnect(_stop)
	Events.sabotage_stopped.emit(sabotage, _player)


func _can_reach(sabotage: Sabotage) -> bool:
	return sabotage.can_perform() \
			and Reach.flat_distance(_player.global_position, sabotage.global_position) <= REACH \
			and not Reach.is_blocked(_player, sabotage.global_position)


func _nearest_sabotage() -> Sabotage:
	var best: Sabotage = null
	var best_distance := INF
	for sabotage: Sabotage in get_tree().get_nodes_in_group("sabotages"):
		var distance := Reach.flat_distance(_player.global_position, sabotage.global_position)
		if distance < best_distance and _can_reach(sabotage):
			best = sabotage
			best_distance = distance
	return best


## De getuige bepaalt zelf of hij dichtbij genoeg is.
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


## Een getuige kan de persoon zelf zijn, of een onderdeel dat eronder hangt.
func _place_of(witness: Node) -> Vector3:
	var body := witness
	while body != null and body is not Person:
		body = body.get_parent()
	if body is Person:
		return body.global_position + Vector3.UP * 1.5
	return witness.global_position if witness is Node3D else _player.global_position
