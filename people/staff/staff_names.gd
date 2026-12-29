class_name StaffNames
## Names and jobs for the staff, as numbers in text/people.csv. That way
## someone with the same seed is the same person in every language, with his own name.
## First names match the model.

const FIRST_NAMES: Dictionary[StringName, String] = {&"men": "NAME_MEN", &"women": "NAME_WOMEN"}
const LAST_NAMES := "NAME_LAST"
const TITLES := "JOB"
