extends RefCounted
## Layer violations that existed when test_layers was written (task 010), each
## with its reason. This list may only get shorter: test_layers fails as soon as
## an exception is no longer needed. Never add to it without Lars' approval.

const WORLD_KNOWS_PEOPLE := "world building block talks to staff or player directly"
const PEOPLE_KNOW_ACCIDENTS := "people or player tools know a specific accident or puzzle part"
const KNOWS_RULES := "talks to the assignment or a screen directly instead of through a signal"
const ROUND_KNOWS_LEVEL := "the round sets up the office level itself"

const UPWARD := {
	"res://world/restricted_area.gd -> res://ui/restricted_notice.gd": KNOWS_RULES,
	"res://world/alarm/fire_alarm.gd -> res://people/staff/gathering.gd": WORLD_KNOWS_PEOPLE,
	"res://world/alarm/fire_alarm.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/people_clips.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/person_actions.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://people/speech.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.tscn -> res://player/toolkit/people/stash_body.gd": WORLD_KNOWS_PEOPLE,
	"res://world/lift_exit.gd -> res://dossier/assignment.gd": KNOWS_RULES,
	"res://round/office_round.gd -> res://office/loose_weapons.gd": ROUND_KNOWS_LEVEL,
	"res://world/spot.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://people/staff/treat_break.gd -> res://accidents/cake/song.wav": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://accidents/cake/cake_clips.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://accidents/cake/cake_plate.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://dossier/assignment.gd": KNOWS_RULES,
	"res://player/toolkit/people/dizzy_stars.gd -> res://accidents/suds/slip_show.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/people/review_form.gd -> res://ui/clipboard/stationery.gd": KNOWS_RULES,
	"res://people/speech.gd -> res://ui/office_hud.gd": KNOWS_RULES,
}

const LEVEL_PATHS := {}
