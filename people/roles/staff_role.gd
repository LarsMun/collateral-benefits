class_name StaffRole
extends Resource
## What someone does for a living, as a data file (people/roles/*.tres). Code asks
## for a property of the role, never which role it is. A new role is a new file.
## The defaults are an ordinary employee.

## Where his fixed work is.
enum Base {
	DESK, ## his own Spot (StaffProfile.desk)
	CLEANING, ## a round past the CLEANING spots
	GUARD_POST, ## a free GUARD spot
}

## Text code of his job title. Empty: a random one from StaffNames.TITLES.
@export var title: String = ""

@export_group("Clothing")
@export var look: Appearance.Role = Appearance.Role.OFFICE

@export_group("Workplace and schedule")
@export var base: Base = Base.DESK
## The daily routine; a script that extends Routine. Empty: the ordinary Routine.
## Whatever he carries with him comes with that routine (the handyman's toolbox).
@export var routine: Script
## He does his fixed work this many times before he goes on an outing.
@export var work_before_break: int = 1
## Fixed outings. Only used when random_errands is off.
@export var errands: Array[StringName] = []
## Outings drawn from the shared pile, with his personality's favourite.
@export var random_errands: bool = true
## While the office is in a panic (nerves 3) he keeps patrolling.
@export var patrols_in_panic: bool = false

@export_group("Card")
## The role layer of his NpcCard: what this role fills in over the default card.
## Empty: everything from the default card.
@export var card: NpcCard

@export_group("Reactions")
## What watches for him; a script that extends Watcher. Empty: Witness.
@export var watcher: Script
## Personalities he can be given, drawn at random. Empty: any. Employees instead
## get the spread (one of everything, a few doubles) when their StaffGroup sits at desks.
@export var personalities: Array[StaffProfile.Personality] = []
## Chances of FLEE, THROW, HIT, FREEZE, HIDE when he fights back (see Fighter).
## Empty: his personality decides.
@export var fight_odds: Array[float] = []
## He mops up blood instead of being alarmed by it (BloodDuty).
@export var mops_blood: bool = false
## He comes when a machine breaks down (CoffeeFault).
@export var repairs_faults: bool = false
## Under tension he seeks out colleagues and may go home.
@export var feels_tension: bool = true
## He is invited when there is cake.
@export var invited_to_treats: bool = true
## He can be the target of a dossier.
@export var can_be_target: bool = true

@export_group("Strength")
@export var max_health: float = 100.0
## Chance he keeps his footing when hit (see Person.poise).
@export var poise: float = 0.0
