class_name LooseWeapons
extends Node
## Puts down usable items at the start of a round. Which spots are filled
## changes per round; the cake knife and the screwdriver are always there.

## A knife for show in this group (the one by the cake) becomes a real one.
const KNIVES := &"loose_knives"
## A marker in this group always gets a screwdriver; the workshop has one.
const SCREWDRIVER_PLACES := &"screwdriver_places"
const CHANCE := 0.75
## Something lies on every desk, at this marker of the workstation.
const DESK_PLACE := ^"DeskPlace"
const DESK_KINDS: Array[ThrownItem.Kind] = [ThrownItem.Kind.MUG, ThrownItem.Kind.STAPLER, ThrownItem.Kind.MUG, ThrownItem.Kind.SCISSORS,
		ThrownItem.Kind.STAPLER, ThrownItem.Kind.MUG]


func _ready() -> void:
	add_to_group(Items.SOURCES)
	# The furniture has to be in the physics first.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for place: Node3D in get_tree().get_nodes_in_group(SCREWDRIVER_PLACES):
		_put(ThrownItem.Kind.SCREWDRIVER, place.global_position)
	for place: LoosePlace in get_tree().get_nodes_in_group(LoosePlace.GROUP):
		if randf() < CHANCE:
			_put(place.kind, place.global_position)
	var desks := get_tree().get_nodes_in_group("workstations")
	desks.shuffle()
	for i in desks.size():
		_put(DESK_KINDS[i % DESK_KINDS.size()], ((desks[i] as Node).get_node(DESK_PLACE) as Node3D).global_position)
	for knife: Node3D in get_tree().get_nodes_in_group(KNIVES):
		knife.visible = false
		_lay(ThrownItem.Kind.CAKE_KNIFE, knife.global_position)


## What always lies there (by the name of its kind, so "screwdriver"), as long
## as the level has a place for it. See Items.can_be_got.
func provides(item: StringName) -> bool:
	return item == StringName(String(ThrownItem.Kind.find_key(ThrownItem.Kind.SCREWDRIVER)).to_lower()) \
			and get_tree().has_group(SCREWDRIVER_PLACES)


func owner_level() -> Node:
	return get_parent().get_parent()


## On whatever stands at that spot: a desktop, a cabinet or a table.
func _put(kind: ThrownItem.Kind, at: Vector3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.3, at + Vector3.UP * 0.02, 1 | 4)
	var hit := (get_parent() as Node3D if get_parent() is Node3D else owner_level() as Node3D) \
			.get_world_3d().direct_space_state.intersect_ray(ray)
	_lay(kind, hit["position"] if not hit.is_empty() else at)


func _lay(kind: ThrownItem.Kind, at: Vector3) -> void:
	var item := ThrownItem.make(owner_level(), kind, at)
	item.lie_still(at, randf() * TAU)
