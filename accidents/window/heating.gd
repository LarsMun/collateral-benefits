class_name Heating
extends Node3D
## The heating under the windows of the open office. Every column of desks has a
## knob. Whoever sits there gets hot and looks for fresh air at the loose window.
## The boiler can only handle one at a time: a second knob closes the first.

## Someone who got too hot is standing at the window.
signal aired(person: Person)

## Desks this close together in x form one column.
const DESK_REACH := 1.5
## Desks further than this from the middle of the room are not under the windows.
const DESK_DEPTH := 4.2

var knobs: Array[RadiatorKnob] = []
## Has the heat already got someone to the window?
var has_lured: bool = false

var _window: Node3D


## Hangs up the knobs in the wall of the loose window. Null if this level has none.
static func place(level: Node) -> Heating:
	var loose := level.get_tree().get_first_node_in_group("loose_windows") as Node3D
	if loose == null:
		return null
	var heating := Heating.new()
	heating.name = "Heating"
	heating._window = loose
	loose.get_parent().add_child(heating)
	return heating


## The loose window the heat drives people to.
func window() -> Node3D:
	return _window


## Every column of desks gets a knob on the nearest radiator in the wall of
## the loose window, on the side of the column. A tie goes to the radiator
## further along x.
func _ready() -> void:
	var shell: Node3D = get_parent()
	var radiators: Array[Node3D] = []
	for radiator: Node3D in get_tree().get_nodes_in_group("radiators"):
		if shell.is_ancestor_of(radiator):
			radiators.append(radiator)
	if radiators.is_empty():
		return
	for x in _columns(shell):
		var radiator := _nearest(shell, radiators, x)
		var offset := x - shell.to_local(radiator.global_position).x
		var knob := RadiatorKnob.new()
		knob.name = "Knob%d" % (knobs.size() + 1)
		knob.heating = self
		knob.radiator = radiator
		knob.side = -1.0 if offset < -0.01 else 1.0
		knob.desks = _desks_at(shell, x)
		knobs.append(knob)
		add_child(knob)


## The x of every column of desks in the room, from low to high.
func _columns(shell: Node3D) -> Array[float]:
	var result: Array[float] = []
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		var at := shell.to_local(desk.global_position)
		if absf(at.z) >= DESK_DEPTH or result.any(func(x: float) -> bool: return absf(x - at.x) < DESK_REACH):
			continue
		result.append(at.x)
	result.sort()
	return result


func _nearest(shell: Node3D, radiators: Array[Node3D], x: float) -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for radiator in radiators:
		var rx := shell.to_local(radiator.global_position).x
		var distance := absf(rx - x)
		if distance < best_distance - 0.01 or (absf(distance - best_distance) <= 0.01 and rx > shell.to_local(best.global_position).x):
			best = radiator
			best_distance = distance
	return best


## As long as the window is in, fresh air can be had there. After that there is a draught everywhere.
func has_window() -> bool:
	return fresh_air_spot() != null


func fresh_air_spot() -> Spot:
	return WindowGap.nearest_spot(get_tree(), _window.global_position)


## This knob opens, so the other one closes.
func favour(chosen: RadiatorKnob) -> void:
	for knob in knobs:
		if knob != chosen:
			knob.cool()


func report_aired(person: Person) -> void:
	has_lured = true
	aired.emit(person)


## The desks in this column, the one by the window first.
func _desks_at(shell: Node3D, x: float) -> Array[Workstation]:
	var result: Array[Workstation] = []
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		var at := shell.to_local(desk.global_position)
		if absf(at.x - x) < DESK_REACH and absf(at.z) < DESK_DEPTH:
			result.append(desk)
	result.sort_custom(func(a: Workstation, b: Workstation) -> bool:
		return a.global_position.z < b.global_position.z)
	return result
