class_name DayPlan
extends Resource
## The settings of the calm day of someone with an NpcCard: he works at his desk
## until a need calls him away (see Need), and goes back afterwards.
## See "Dagindeling" in docs/ontwerp.md.

const DEFAULT_PATH := "res://people/staff/day_plan.tres"

## Between two outings he sits at his desk at least this long.
@export var min_desk_seconds: float = 45.0
## After this long at his desk he gets up, even without a need.
@export var max_desk_seconds: float = 120.0
## Where he goes when he gets up without a need: one of these errands, at a free spot.
@export var roam_errands: Array[StringName] = [&"window", &"meeting", &"copier", &"lunch"]
## At whims 10 the time between two outings varies this much either way (0.6: 40 to 160%).
## At whims 0 it is fixed.
@export_range(0.0, 0.95) var whims_spread: float = 0.6
## How long an errand takes at tempo 0 (a dawdler), as a part of the normal duration.
@export var slowest_tempo: float = 1.5
## How long an errand takes at tempo 10 (in a hurry), as a part of the normal duration.
@export var fastest_tempo: float = 0.6


## Duration factor for an errand at this tempo; 5 is normal (1.0).
func tempo_factor(tempo: int) -> float:
	var t := clampi(tempo, 0, 10)
	if t <= 5:
		return lerpf(slowest_tempo, 1.0, t / 5.0)
	return lerpf(1.0, fastest_tempo, (t - 5) / 5.0)


## The spread of the time between outings at these whims, 0 to whims_spread.
func spread(whims: int) -> float:
	return whims_spread * clampi(whims, 0, 10) / 10.0
