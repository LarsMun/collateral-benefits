extends Node
## Centrale signals (autoload "Events"). Systemen luisteren hiernaar in plaats
## van elkaar rechtstreeks aan te roepen.

## Iemand heeft iets gesaboteerd. Getuigen beslissen zelf of ze het zagen.
## De speler is bezig of houdt ermee op. In die tijd kan iemand hem betrappen.
signal sabotage_started(sabotage: Sabotage, actor: Node3D)
signal sabotage_stopped(sabotage: Sabotage, actor: Node3D)
signal sabotage_performed(sabotage: Sabotage, actor: Node3D)
signal sabotage_restored(sabotage: Sabotage)
signal accident_phase_changed(accident: Accident, phase: Accident.Phase)
signal accident_struck(accident: Accident, victims: Array[Node3D])
signal person_died(person: Person, cause: StringName)
## Iemand zag de speler saboteren en gaat het melden.
signal person_alarmed(person: Person)
## Iemand weet nu wie de speler is: een getuige, zolang hij leeft.
signal player_recognised(person: Person)
## De getuige is kalm of tegengehouden en meldt niets.
signal person_calmed(person: Person)
## De bewaking weet het en komt eraan.
signal alarm_raised(person: Person)
signal alarm_cleared
## De bewaker heeft de speler te pakken: level mislukt.
signal player_caught(guard: Person)
## Bij het begin van een ronde: het personeel is verdeeld en het doelwit gekozen.
signal staff_ready(profiles: Array[StaffProfile])
signal target_chosen(target: StaffProfile)
