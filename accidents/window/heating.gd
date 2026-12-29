class_name Heating
extends Node3D
## The heating under the windows of the open office. Every column of desks has a
## knob. Whoever sits there gets hot and looks for fresh air at the loose window.
## The boiler can only handle one at a time: a second knob closes the first.

## Someone who got too hot is standing at the window.
signal aired(person: Person)

## Per column of desks: the window with the radiator, which side the knob is on, and
## where the desks stand (x in the room).
const COLUMNS: Array[Array] = [
	["Window1", 1.0, -8.5],
	["Window3", 1.0, -4.5],
	["Window5", 1.0, -0.5],
	["Window7", -1.0, 3.5],
	["Window8", 1.0, 7.5],
]
const DESK_REACH := 1.5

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


func _ready() -> void:
	var shell: Node3D = get_parent()
	for column in COLUMNS:
		var knob := RadiatorKnob.new()
		knob.name = "Knob%d" % (knobs.size() + 1)
		knob.heating = self
		knob.radiator = shell.get_node("Windows/%s/Radiator" % column[0])
		knob.side = column[1]
		knob.desks = _desks_at(shell, column[2])
		knobs.append(knob)
		add_child(knob)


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
		if absf(at.x - x) < DESK_REACH and absf(at.z) < 4.2:
			result.append(desk)
	result.sort_custom(func(a: Workstation, b: Workstation) -> bool:
		return a.global_position.z < b.global_position.z)
	return result
