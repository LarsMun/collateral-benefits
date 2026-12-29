class_name FaultReport
extends Sabotage
## Reporting a fault: innocent, without tools, and it calls the
## handyman over here. The pencil sees a Sabotage in it, but no
## sabotage_performed goes out and it takes no time at all, so witnesses do not react.

const COOLDOWN := 30.0
const GROUP := &"reported_faults"

## Where you can report something: the group the furniture is in, and the code
## of the place.
const PLACES: Dictionary[StringName, String] = {
	&"vending_machines": "FAULT_AT_VENDING",
	&"printers": "FAULT_AT_PRINTER",
	&"server_consoles": "FAULT_AT_SERVER",
	&"hand_dryers": "FAULT_AT_TOILETS",
	&"air_units": "FAULT_AT_BALCONY",
}

## Code of the place, see PLACES.
var where: String = ""

var _cooldown: float = 0.0


func is_innocent() -> bool:
	return true


## Hangs a report on every place in this level, if there is none yet.
static func place_all(tree: SceneTree) -> void:
	for group in PLACES:
		for node in tree.get_nodes_in_group(group):
			if node.has_node("FaultReport"):
				continue
			var report := FaultReport.new()
			report.name = "FaultReport"
			report.label = "ACTION_REPORT_FAULT"
			report.work_time = 0.0
			report.where = PLACES[group]
			report.position.z = 0.35 # the front
			node.add_child(report)


func _ready() -> void:
	super()
	add_to_group("fault_reports")


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func can_perform() -> bool:
	return _cooldown <= 0.0 and not is_in_group(GROUP)


## Deliberately without super(): that reports it to the witnesses.
func perform(_actor: Node3D) -> bool:
	if not can_perform():
		return false
	add_to_group(GROUP)
	get_tree().call_group("fault_reports", "start_cooldown")
	get_tree().call_group("office_hud", "announce", Texts.pick("FAULT_REPORTED", {"where": Texts.one(where)}))
	performed.emit()
	return true


func start_cooldown() -> void:
	_cooldown = COOLDOWN


## The handyman has looked at it.
func close() -> void:
	remove_from_group(GROUP)
