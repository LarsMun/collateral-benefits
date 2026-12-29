extends Node
## Central signals (autoload "Events"). Systems listen to these instead
## of calling each other directly.

## Someone sabotaged something. Witnesses decide for themselves whether they saw it.
## The player is busy or stops. During that time someone can catch him.
signal sabotage_started(sabotage: Sabotage, actor: Node3D)
signal sabotage_stopped(sabotage: Sabotage, actor: Node3D)
signal sabotage_performed(sabotage: Sabotage, actor: Node3D)
signal sabotage_restored(sabotage: Sabotage)
signal accident_phase_changed(accident: Accident, phase: Accident.Phase)
signal accident_struck(accident: Accident, victims: Array[Node3D])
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
## At the start of a round: the staff is assigned and the target chosen.
signal staff_ready(profiles: Array[StaffProfile])
signal target_chosen(target: StaffProfile)
