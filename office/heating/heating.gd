class_name Heating
extends Node3D
## De verwarming onder de ramen van de kantoortuin. Elke kolom bureaus heeft een
## knop. Wie daar zit, krijgt het warm en zoekt frisse lucht bij het losse raam.
## De ketel kan er maar één tegelijk aan: een tweede knop zet de eerste dicht.

## Iemand die het te warm kreeg, staat bij het raam.
signal aired(person: Person)

const SHELL := ^"Floor/Rooms/Kantoortuin/OpenOffice/Shell"
## Per kolom bureaus: het raam met de radiator, aan welke kant de knop zit, en
## waar de bureaus staan (x in de ruimte).
const COLUMNS: Array[Array] = [
	["Window1", 1.0, -8.5],
	["Window3", 1.0, -4.5],
	["Window5", 1.0, -0.5],
	["Window7", -1.0, 3.5],
	["Window8", 1.0, 7.5],
]
const DESK_REACH := 1.5

var knobs: Array[RadiatorKnob] = []
## Heeft de warmte al iemand naar het raam gekregen?
var has_lured: bool = false

var _window: Node3D


## Hangt de knoppen op. Null als dit level geen kantoortuin heeft.
static func place(level: Node) -> Heating:
	var shell := level.get_node_or_null(SHELL)
	if shell == null:
		return null
	var heating := Heating.new()
	heating.name = "Heating"
	heating._window = shell.get_node("LooseWindow")
	shell.add_child(heating)
	return heating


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


## Zolang het raam erin zit, is daar frisse lucht te halen. Daarna tocht het overal.
func has_window() -> bool:
	return fresh_air_spot() != null


func fresh_air_spot() -> Spot:
	return WindowGap.nearest_spot(get_tree(), _window.global_position)


## Deze knop gaat open, dus de andere dicht.
func favour(chosen: RadiatorKnob) -> void:
	for knob in knobs:
		if knob != chosen:
			knob.cool()


func report_aired(person: Person) -> void:
	has_lured = true
	aired.emit(person)


## De bureaus in deze kolom, die bij het raam eerst.
func _desks_at(shell: Node3D, x: float) -> Array[Workstation]:
	var result: Array[Workstation] = []
	for desk: Workstation in get_tree().get_nodes_in_group("workstations"):
		var at := shell.to_local(desk.global_position)
		if absf(at.x - x) < DESK_REACH and absf(at.z) < 4.2:
			result.append(desk)
	result.sort_custom(func(a: Workstation, b: Workstation) -> bool:
		return a.global_position.z < b.global_position.z)
	return result
