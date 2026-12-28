class_name PencilReview
extends PersonSabotage
## De beoordeling met één punt afronden. Dit is geen ongeval: wie het lichaam
## vindt, belt de bewaking.

const CAUSE := &"pencil"
const VERDICTS: Array[String] = ["Onvoldoende. Punt.", "Geen groeipotentieel. Punt.",
		"Afgerond naar beneden.", "Verdere ontwikkeling niet voorzien."]
## Voor de melding van de AI.
const REPORTS: Array[String] = [
	"De beoordeling van {naam} is afgerond. Met potlood, dus formeel nog te wijzigen.",
	"{naam} is op één punt beoordeeld. Het was een scherp punt.",
	"{naam} is uitgeschreven. Dit staat niet in het ongevallenregister, want het was geen ongeval.",
	"Het functioneringsgesprek met {naam} was kort en eenzijdig.",
	"{naam} had nog feedback. Het formulier was al vol.",
]


func _init() -> void:
	label = "beoordeling afronden met potlood"
	work_time = 1.2
	clip = PeopleClips.REVIEW
	icon = &"pencil"


func can_perform() -> bool:
	return actions.is_down() and person.is_unconscious() and actions.is_lying()


func can_be_done_by(actor: Node3D) -> bool:
	return can_perform() and actions.is_within_reach_of(actor)


func _do(actor: Node3D) -> bool:
	ReviewForm.pin_to(person)
	PeopleClips.play(person.look, PeopleClips.KICK, 0.05)
	person.health.take_damage(INF, CAUSE)
	Sfx.play(person, &"stamp", global_position, -4.0)
	Speech.say(actor, VERDICTS.pick_random())
	return true
