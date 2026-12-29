class_name LoosePlace
extends Marker3D
## A spot in a level where something to fight with may lie at the start of a
## round (see LooseWeapons). It lies on whatever stands below the marker.

const GROUP := &"loose_places"

@export var kind: ThrownItem.Kind = ThrownItem.Kind.MUG


func _enter_tree() -> void:
	add_to_group(GROUP)
