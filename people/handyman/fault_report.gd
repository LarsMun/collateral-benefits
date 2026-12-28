class_name FaultReport
extends Sabotage
## Een storing melden: onschuldig, zonder gereedschap, en het roept de
## klusjesman hierheen. Het potlood ziet er een Sabotage in, maar er gaat geen
## sabotage_performed uit en het duurt geen tel, dus getuigen reageren niet.

const COOLDOWN := 30.0
const GROUP := &"reported_faults"

## Waar je iets kunt melden. Paden gaan vanaf de ruimte.
const PLACES: Array[Dictionary] = [
	{"room": "Kantine", "node": ^"Furniture/VendingMachine", "where": "bij de frisdrankautomaat"},
	{"room": "Kantoortuin", "node": ^"OpenOffice/Furniture/Printer", "where": "bij de printer"},
	{"room": "Serverruimte", "node": ^"Furniture/Console", "where": "in de serverruimte"},
	{"room": "Toiletten", "node": ^"Decor/HandDryer", "where": "in de toiletten"},
	{"room": "Rookbalkon", "node": ^"Furniture/AirUnit", "where": "op het rookbalkon"},
]
const ANNOUNCEMENTS: Array[String] = [
	"Storing gemeld {waar}. Bedankt voor uw observatie.",
	"Storing gemeld {waar}. Er was niets kapot, maar nu wel iets te doen.",
	"Storing gemeld {waar}. Uw melding is belangrijk voor de statistiek.",
]

var where: String = ""

var _cooldown: float = 0.0


## Hangt aan elke plek in dit level een melding, als die er nog niet hangt.
static func place_all(tree: SceneTree) -> void:
	for room: OfficeRoom in tree.get_nodes_in_group("rooms"):
		for place in PLACES:
			var node := room.get_node_or_null(place["node"]) if room.display_name == place["room"] else null
			if node == null or node.has_node("FaultReport"):
				continue
			var report := FaultReport.new()
			report.name = "FaultReport"
			report.label = "storing melden"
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
	var text: String = ANNOUNCEMENTS.pick_random()
	get_tree().call_group("office_hud", "announce", text.format({"waar": where}))
	performed.emit()
	return true


func start_cooldown() -> void:
	_cooldown = COOLDOWN


## De klusjesman heeft ernaar gekeken.
func close() -> void:
	remove_from_group(GROUP)
