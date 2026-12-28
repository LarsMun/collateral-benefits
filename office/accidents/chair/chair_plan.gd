class_name ChairPlan
extends RefCounted
## De drie stappen voor de bureaustoel: gereedschap, onderdeel, gelegenheid.

const TOOL := &"tool"
const PART := &"part"
const OPPORTUNITY := &"opportunity"

const TOOL_HINTS: Array[String] = [
	"De klusjesman leent nooit iets uit. Vrijwillig.",
	"Onderhoud begint met gereedschap. Het gereedschap begint bij iemand anders.",
	"Eén collega heeft altijd gereedschap bij zich. Zelden een planning.",
]
const PART_HINTS: Array[String] = [
	"Niet alles wat is afgekeurd, is ook weggegooid.",
	"Afgekeurde onderdelen liggen achter een deur die niet voor u bedoeld is.",
	"Bij de liften wordt veel bewaard. Vooral wat niemand meer mag gebruiken.",
]
const OPPORTUNITY_HINTS: Array[String] = [
	"Met publiek werkt u minder nauwkeurig. Regel minder publiek.",
	"Een kantoortuin loopt zelden vanzelf leeg. Zelden is niet nooit.",
	"Medewerkers lopen graag weg voor lawaai. Of er juist naartoe.",
]


static func create(player: Node3D, workstation: Node3D) -> AccidentPlan:
	var has := func(item: StringName) -> bool:
		return is_instance_valid(player) and Items.of(player).has(item)
	var steps: Array[PlanStep] = [
		PlanStep.new(TOOL, "Steeksleutel geregeld. Niet getekend voor ontvangst.", TOOL_HINTS,
				"Gereedschap geregistreerd als geleend. Retourdatum: onbekend.",
				has.bind(&"wrench")),
		PlanStep.new(PART, "Afgekeurde gasveer gevonden. Keurig afgekeurd.", PART_HINTS,
				"Afgekeurd onderdeel weer in omloop. Het milieu dankt u.",
				has.bind(&"gas_spring")),
		PlanStep.new(OPPORTUNITY, "Kantoortuin leeg gekregen. Blijft niet zo.", OPPORTUNITY_HINTS,
				"De kantoortuin is leeg. De productiviteit blijft gelijk.",
				func() -> bool: return is_instance_valid(workstation) and ChairSabotage.is_deserted(workstation)),
	]
	return AccidentPlan.new(&"office_chair", steps)
