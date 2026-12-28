class_name StaffProfile
extends Resource
## Wie iemand is: naam, functie, uiterlijk en persoonlijkheid. Alleen gegevens.
## Het personeel krijgt er een bij het begin van een ronde; het dossier leest hem.

enum Job { EMPLOYEE, CLEANER, GUARD, HANDYMAN }
enum Personality { NONE, COFFEE, SMOKER, TALKER, PANICKER }

@export var display_name: String = "Medewerker"
## Functie zoals op het dossier, al vertaald, bijvoorbeeld "Junior Synergy Coordinator".
@export var title: String = ""
@export var job: Job = Job.EMPLOYEE
@export var personality: Personality = Personality.NONE
@export var appearance: Appearance
## Naam van de Spot waar hij werkt, of leeg.
@export var desk: StringName = &""
## Wie dit speelt, zodra hij op de verdieping staat.
var person: Person
