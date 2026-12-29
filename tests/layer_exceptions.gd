extends RefCounted
## Layer violations that existed when test_layers was written (task 010), each
## with its reason. This list may only get shorter: test_layers fails as soon as
## an exception is no longer needed. Never add to it without Lars' approval.

const WORLD_KNOWS_PEOPLE := "world building block talks to staff or player directly"

const UPWARD := {
	"res://world/alarm/fire_alarm.gd -> res://people/staff/gathering.gd": WORLD_KNOWS_PEOPLE,
	"res://world/alarm/fire_alarm.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/people_clips.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/person_actions.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://people/speech.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.tscn -> res://player/toolkit/people/stash_body.gd": WORLD_KNOWS_PEOPLE,
	"res://world/spot.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
}

const LEVEL_PATHS := {}

## Names of rooms and places from a level scene, used below the level layer
## (found in the last round of task 014).
const FOREIGN_NAMES := {}
