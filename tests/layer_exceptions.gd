extends RefCounted
## Layer violations that existed when test_layers was written (task 010), each
## with its reason. This list may only get shorter: test_layers fails as soon as
## an exception is no longer needed. Never add to it without Lars' approval.

const BASE_KNOWS_PEOPLE := "base reacts to people and their look directly instead of through a shared base"
const BASE_KNOWS_WORLD := "base looks up rooms and views, which are still in office/ (task 011)"
const WORLD_KNOWS_PEOPLE := "world building block talks to staff or player directly"
const PEOPLE_KNOW_ACCIDENTS := "people or player tools know a specific accident or puzzle part"
const KNOWS_RULES := "talks to the assignment or a screen directly instead of through a signal"
const ROUND_KNOWS_LEVEL := "the round sets up the office level itself (task 011)"
const LEVEL_PATH := "finds a place in the office level by a fixed path instead of a Spot or group"

const UPWARD := {
	"res://components/footsteps.gd -> res://people/look/character_look.gd": BASE_KNOWS_PEOPLE,
	"res://components/footsteps.gd -> res://office/office_room.gd": BASE_KNOWS_WORLD,
	"res://core/events.gd -> res://people/person.gd": BASE_KNOWS_PEOPLE,
	"res://core/events.gd -> res://people/staff_profile.gd": BASE_KNOWS_PEOPLE,
	"res://core/restricted_area.gd -> res://office/office_room.gd": BASE_KNOWS_WORLD,
	"res://core/restricted_area.gd -> res://ui/restricted_notice.gd": KNOWS_RULES,
	"res://core/spill.gd -> res://people/person.gd": BASE_KNOWS_PEOPLE,
	"res://effects/blood_layer.gd -> res://office/view/room_view.gd": BASE_KNOWS_WORLD,
	"res://effects/bloody_soles.gd -> res://people/look/character_look.gd": BASE_KNOWS_PEOPLE,
	"res://effects/gore.gd -> res://people/look/character_look.gd": BASE_KNOWS_PEOPLE,
	"res://office/alarm/fire_alarm.gd -> res://people/staff/gathering.gd": WORLD_KNOWS_PEOPLE,
	"res://office/alarm/fire_alarm.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://office/furniture/broom_closet.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://office/furniture/broom_closet.gd -> res://player/toolkit/people/people_clips.gd": WORLD_KNOWS_PEOPLE,
	"res://office/furniture/broom_closet.gd -> res://player/toolkit/people/person_actions.gd": WORLD_KNOWS_PEOPLE,
	"res://office/furniture/broom_closet.gd -> res://security/witness/speech.gd": WORLD_KNOWS_PEOPLE,
	"res://office/furniture/broom_closet.tscn -> res://player/toolkit/people/stash_body.gd": WORLD_KNOWS_PEOPLE,
	"res://office/lift_exit.gd -> res://dossier/assignment.gd": KNOWS_RULES,
	"res://office/office_round.gd -> res://office/loose_weapons.gd": ROUND_KNOWS_LEVEL,
	"res://office/spot.gd -> res://people/person.gd": WORLD_KNOWS_PEOPLE,
	"res://people/staff/treat_break.gd -> res://office/accidents/cake/song.wav": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://office/accidents/cake/cake_clips.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://office/accidents/cake/cake_plate.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://people/staff/treat_break.gd -> res://dossier/assignment.gd": KNOWS_RULES,
	"res://player/toolkit/people/dizzy_stars.gd -> res://office/accidents/suds/slip_show.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/people/review_form.gd -> res://ui/clipboard/stationery.gd": KNOWS_RULES,
	"res://player/toolkit/pencil.gd -> res://office/network/network_label.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/pencil.gd -> res://office/accidents/computer/computer_sabotage.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://player/toolkit/pencil.gd -> res://office/accidents/coffee/desk_cup.gd": PEOPLE_KNOW_ACCIDENTS,
	"res://security/witness/speech.gd -> res://ui/office_hud.gd": KNOWS_RULES,
}

const LEVEL_PATHS := {
	"res://office/accidents/cake/birthday_entry.gd: Floor/Rooms/Security/Furniture/Console": LEVEL_PATH,
	"res://office/accidents/cake/cake_plan.gd: Floor/Rooms/Workshop/Furniture/Crate": LEVEL_PATH,
	"res://office/accidents/cake/cake_plan.gd: Floor/Rooms/Canteen/Furniture/Cake/CakeAccident/Sabotage": LEVEL_PATH,
	"res://office/accidents/coffee/coffee_plan.gd: Floor/Rooms/Canteen/Furniture/CoffeeMachine/CoffeeAccident": LEVEL_PATH,
	"res://office/accidents/coffee/coffee_plan.gd: Floor/Rooms/Toilets/Furniture/CleaningCart": LEVEL_PATH,
	"res://office/accidents/copier/copier_plan.gd: Floor/Rooms/CopyRoom/Furniture/Copier/CopierAccident": LEVEL_PATH,
	"res://office/accidents/copier/take_panel_key.gd: Floor/Rooms/Security/Decor/KeyCabinet": LEVEL_PATH,
	"res://office/accidents/suds/floor_sign.gd: Floor/Rooms/Toilets/Furniture/WetFloorSign": LEVEL_PATH,
	"res://office/accidents/suds/suds_plan.gd: Floor/Rooms/Toilets/Furniture/Bucket/SudsBucket": LEVEL_PATH,
	"res://office/heating/heating.gd: Floor/Rooms/OpenOffice/Interior/Shell": LEVEL_PATH,
	"res://office/lift_exit.gd: Floor/Corridor/Furniture/Lift": LEVEL_PATH,
	"res://office/office_round.gd: Floor/Rooms/OpenOffice/Interior/Shell/LooseWindow": LEVEL_PATH,
	"res://office/office_round.gd: Floor/Rooms/CopyRoom/Furniture/Copier": LEVEL_PATH,
	"res://office/office_round.gd: Floor/Rooms/Canteen/Furniture/CoffeeMachine": LEVEL_PATH,
	"res://office/office_round.gd: Floor/Rooms/Canteen/Furniture/Cake": LEVEL_PATH,
	"res://office/office_round.gd: Floor/Rooms/Toilets/Furniture/Bucket": LEVEL_PATH,
	"res://office/office_round.gd: Floor": LEVEL_PATH,
}
