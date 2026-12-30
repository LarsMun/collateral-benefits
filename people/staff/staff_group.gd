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

## Personal NpcCards, in order: the first person of this group gets the first
## card, and so on. Whoever has none only gets the card of his role.
@export var cards: Array[NpcCard] = []
