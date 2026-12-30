class_name StaffProfile
extends Resource
## Who someone is: name, role, appearance and personality. Data only.
## Staff get one at the start of a round; the dossier reads it.

enum Personality { NONE, COFFEE, SMOKER, TALKER, PANICKER }

@export var display_name: String = "Employee"
## Job as on the dossier, already translated, for example "Junior Synergy Coordinator".
@export var title: String = ""
## What he does for a living. The defaults of StaffRole are an ordinary employee.
@export var role: StaffRole = StaffRole.new()
@export var personality: Personality = Personality.NONE
@export var appearance: Appearance
## Name of the Spot where he works, or empty.
@export var desk: StringName = &""
## His personal layer of the NpcCard, over that of his role. Empty: none.
@export var card: NpcCard
## Draws his random card fields: the same round seed gives the same numbers, and
## two people with the same random range still differ.
@export var card_seed: int = 0
## Who plays this, as soon as he is on the floor.
var person: Person


## Does he have a card of his own or through his role? Without one he keeps the
## old daily routine; the default card alone does not count.
func has_card() -> bool:
	return card != null or (role != null and role.card != null)


## His number for an NpcCard field, through all three layers.
func card_number(field: StringName) -> int:
	return NpcCard.resolve(field, card_seed, role.card if role != null else null, card)
