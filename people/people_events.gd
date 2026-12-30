extends Node
## Signals about persons, the player and the staff (autoload "PeopleEvents").
## Systems in higher layers listen to these instead of calling people directly.

signal person_died(person: Person, cause: StringName)
## Someone saw the player sabotage and is going to report it.
signal person_alarmed(person: Person)
## Someone now knows who the player is: a witness, as long as he lives.
signal player_recognised(person: Person)
## The witness is calm or was stopped and reports nothing.
signal person_calmed(person: Person)
## Security knows and is on its way.
signal alarm_raised(person: Person)
signal alarm_cleared
## The guard has caught the player: level failed.
signal player_caught(guard: Person)
## The player can do nothing any more (dead, caught or the round is over).
## Screens he had open, such as the clipboard, close.
signal player_stopped
## At the start of a round: the staff is assigned and the target chosen.
signal staff_ready(profiles: Array[StaffProfile])
signal target_chosen(target: StaffProfile)
