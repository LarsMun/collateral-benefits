extends RefCounted
## Layer violations that existed when test_layers was written (task 010), each
## with its reason. This list may only get shorter: test_layers fails as soon as
## an exception is no longer needed. Never add to it without Lars' approval.

const WORLD_KNOWS_PEOPLE := "world building block talks to staff or player directly"
const PEOPLE_KNOW_ACCIDENTS := "people or player tools know a specific accident or puzzle part"
const KNOWS_RULES := "talks to the assignment or a screen directly instead of through a signal"
const ROUND_KNOWS_LEVEL := "the round sets up the office level itself"
const LEVEL_PATH := "finds a place in the office level by a fixed path instead of a Spot or group"

const UPWARD := {
	"res://world/restricted_area.gd -> res://ui/restricted_notice.gd": KNOWS_RULES,
	"res://world/alarm/fire_alarm.gd -> res://people/staff/gathering.gd": WORLD_KNOWS_PEOPLE,
	"res://world/alarm/fire_alarm.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/people_clips.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://player/toolkit/people/person_actions.gd": WORLD_KNOWS_PEOPLE,
	"res://world/furniture/broom_closet.gd -> res://security/witness/speech.gd": WORLD_KNOWS_PEOPLE,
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
	"res://player/toolkit/pencil.gd -> res://accidents/shared/network/network_label.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/pencil.gd -> res://accidents/computer/computer_sabotage.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/pencil.gd -> res://accidents/coffee/desk_cup.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://security/witness/speech.gd -> res://ui/office_hud.gd": KNOWS_RULES,
}

const LEVEL_PATHS := {
	"res://accidents/cake/birthday_entry.gd: Floor/Rooms/Security/Furniture/Console": LEVEL_PATH,
	"res://accidents/cake/cake_plan.gd: Floor/Rooms/Workshop/Furniture/Crate": LEVEL_PATH,
	"res://accidents/cake/cake_plan.gd: Floor/Rooms/Canteen/Furniture/Cake/CakeAccident/Sabotage": LEVEL_PATH,
	"res://accidents/coffee/coffee_plan.gd: Floor/Rooms/Canteen/Furniture/CoffeeMachine/CoffeeAccident": LEVEL_PATH,
	"res://accidents/coffee/coffee_plan.gd: Floor/Rooms/Toilets/Furniture/CleaningCart": LEVEL_PATH,
	"res://accidents/copier/copier_plan.gd: Floor/Rooms/CopyRoom/Furniture/Copier/CopierAccident": LEVEL_PATH,
	"res://accidents/copier/take_panel_key.gd: Floor/Rooms/Security/Decor/KeyCabinet": LEVEL_PATH,
	"res://accidents/suds/floor_sign.gd: Floor/Rooms/Toilets/Furniture/WetFloorSign": LEVEL_PATH,
	"res://accidents/suds/suds_plan.gd: Floor/Rooms/Toilets/Furniture/Bucket/SudsBucket": LEVEL_PATH,
	"res://accidents/window/heating.gd: Floor/Rooms/OpenOffice/Interior/Shell": LEVEL_PATH,
	"res://world/lift_exit.gd: Floor/Corridor/Furniture/Lift": LEVEL_PATH,
	"res://round/office_round.gd: Floor/Rooms/OpenOffice/Interior/Shell/LooseWindow": LEVEL_PATH,
	"res://round/office_round.gd: Floor/Rooms/CopyRoom/Furniture/Copier": LEVEL_PATH,
	"res://round/office_round.gd: Floor/Rooms/Canteen/Furniture/CoffeeMachine": LEVEL_PATH,
	"res://round/office_round.gd: Floor/Rooms/Canteen/Furniture/Cake": LEVEL_PATH,
	"res://round/office_round.gd: Floor/Rooms/Toilets/Furniture/Bucket": LEVEL_PATH,
	"res://round/office_round.gd: Floor": LEVEL_PATH,
}
