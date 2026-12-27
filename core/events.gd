extends Node
## Centrale signals (autoload "Events"). Systemen luisteren hiernaar in plaats
## van elkaar rechtstreeks aan te roepen.

## Iemand heeft iets gesaboteerd. Getuigen beslissen zelf of ze het zagen.
signal sabotage_performed(sabotage: Sabotage, actor: Node3D)
signal sabotage_restored(sabotage: Sabotage)
signal accident_phase_changed(accident: Accident, phase: Accident.Phase)
signal accident_struck(accident: Accident, victims: Array[Node3D])
signal person_died(person: Person, cause: StringName)
