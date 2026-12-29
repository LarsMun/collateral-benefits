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
## Who plays this, as soon as he is on the floor.
var person: Person
