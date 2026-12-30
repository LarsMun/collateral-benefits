class_name StaffLists
extends RefCounted
## Test help: changed copies of a level's StaffList, without touching the original.


## A copy with only these roles, or with all roles but these.
static func only(list: StaffList, roles: Array[StaffRole], keep: bool = true) -> StaffList:
	var copy := StaffList.new()
	for group in list.groups:
		if (group.role in roles) == keep:
			copy.groups.append(group.duplicate())
	return copy


## A copy with one group more at the end.
static func plus(list: StaffList, group: StaffGroup) -> StaffList:
	var copy := only(list, [], false)
	copy.groups.append(group)
	return copy


## A group of this many people of one role.
static func group_of(role: StaffRole, count: int, own_randomness: bool = false) -> StaffGroup:
	var group := StaffGroup.new()
	group.role = role
	group.count = count
	group.keeps_others = own_randomness
	return group
