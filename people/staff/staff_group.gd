class_name StaffGroup
extends Resource
## How many people of one role a level has. A level lists these in a StaffList.

@export var role: StaffRole
@export var count: int = 1
## Each gets a desk of his own (a DESK spot), as long as there are any. Together
## they get the spread of personalities: one of everything, a few doubles.
@export var at_desks: bool = false
## Drawn with randomness of its own, so that adding or removing this group
## leaves the rest of the staff of a seed the same.
@export var keeps_others: bool = false


static func of(new_role: StaffRole, new_count: int, own_randomness: bool = false) -> StaffGroup:
	var group := StaffGroup.new()
	group.role = new_role
	group.count = new_count
	group.keeps_others = own_randomness
	return group
