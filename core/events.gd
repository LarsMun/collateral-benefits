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
## A short announcement by the office AI, already translated. The HUD shows it.
signal announced(text: String)
## Someone says a line, already translated. The HUD draws it as a speech bubble.
signal said(speaker: Node3D, line: String, seconds: float)
