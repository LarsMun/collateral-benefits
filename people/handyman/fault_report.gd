class_name FaultReport
extends Sabotage
## Een storing melden: onschuldig, zonder gereedschap, en het roept de
## klusjesman hierheen. Het potlood ziet er een Sabotage in, maar er gaat geen
## sabotage_performed uit en het duurt geen tel, dus getuigen reageren niet.

const COOLDOWN := 30.0
const GROUP := &"reported_faults"

## Waar je iets kunt melden. "room" is de naam van de node, paden
## gaan vanaf daar.
const PLACES: Array[Dictionary] = [
	{"room": "Kantine", "node": ^"Furniture/VendingMachine", "where": "FAULT_AT_VENDING"},
	{"room": "Kantoortuin", "node": ^"OpenOffice/Furniture/Printer", "where": "FAULT_AT_PRINTER"},
	{"room": "Serverruimte", "node": ^"Furniture/Console", "where": "FAULT_AT_SERVER"},
	{"room": "Toiletten", "node": ^"Decor/HandDryer", "where": "FAULT_AT_TOILETS"},
	{"room": "Rookbalkon", "node": ^"Furniture/AirUnit", "where": "FAULT_AT_BALCONY"},
]

## Code van de plek, zie PLACES.
var where: String = ""

var _cooldown: float = 0.0


func is_innocent() -> bool:
	return true


## Hangt aan elke plek in dit level een melding, als die er nog niet hangt.
static func place_all(tree: SceneTree) -> void:
	for room: OfficeRoom in tree.get_nodes_in_group("rooms"):
		for place in PLACES:
			var node := room.get_node_or_null(place["node"]) if room.name == place["room"] else null
			if node == null or node.has_node("FaultReport"):
				continue
			var report := FaultReport.new()
			report.name = "FaultReport"
			report.label = "ACTION_REPORT_FAULT"
			report.work_time = 0.0
			report.where = place["where"]
			report.position.z = 0.35 # de voorkant
			node.add_child(report)


func _ready() -> void:
	super()
	add_to_group("fault_reports")


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func can_perform() -> bool:
	return _cooldown <= 0.0 and not is_in_group(GROUP)


## Bewust zonder super(): die meldt het aan de getuigen.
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


## De klusjesman heeft ernaar gekeken.
func close() -> void:
	remove_from_group(GROUP)
