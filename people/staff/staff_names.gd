class_name StaffNames
## Namen en functies voor het personeel, als nummers in text/people.csv. Zo is
## iemand met dezelfde seed in elke taal dezelfde persoon, met zijn eigen naam.
## Voornamen passen bij het model.

const FIRST_NAMES: Dictionary[StringName, String] = {&"men": "NAME_MEN", &"women": "NAME_WOMEN"}
const LAST_NAMES := "NAME_LAST"
const TITLES := "JOB"
const CLEANER_TITLE := "JOB_CLEANER"
const HANDYMAN_TITLE := "JOB_HANDYMAN"
const GUARD_TITLE := "JOB_GUARD"
