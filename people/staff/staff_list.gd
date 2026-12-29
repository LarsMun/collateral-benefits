class_name StaffList
extends Resource
## Who works in a level: per role, how many. The level holds one; StaffSpawner
## places them in this order.

@export var groups: Array[StaffGroup] = []


## A copy with only these roles, or with all roles but these.
func only(roles: Array[StaffRole], keep: bool = true) -> StaffList:
	var copy := StaffList.new()
	for group in groups:
		if (group.role in roles) == keep:
			copy.groups.append(group.duplicate())
	return copy


## A copy with one group more at the end.
func plus(group: StaffGroup) -> StaffList:
	var copy := only([], false)
	copy.groups.append(group)
	return copy
