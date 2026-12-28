class_name LooseWeapons
extends Node
## Legt aan het begin van een ronde bruikbare spullen neer. Welke plekken gevuld
## zijn, wisselt per ronde; taartmes en schroevendraaier liggen er altijd.

const KNIFE := ^"Floor/Rooms/Kantine/Furniture/Cake/Knife"
## [voorwerp, ruimte, plek op de vloer]. De hoogte zoekt hij zelf.
const PLACES: Array[Array] = [
	[ThrownItem.Kind.SCREWDRIVER, &"Serverruimte", Vector3(17.5, 0, -0.3)],
	[ThrownItem.Kind.SCISSORS, &"Kopieerruimte", Vector3(-16.1, 0, 1.9)],
	[ThrownItem.Kind.SCISSORS, &"Vergaderzaal", Vector3(2.53, 0, -8.2)],
	[ThrownItem.Kind.STAPLER, &"Bewaking", Vector3(16.2, 0, 4.6)],
	[ThrownItem.Kind.MUG, &"Vergaderzaal", Vector3(6.35, 0, -9.3)],
	[ThrownItem.Kind.MUG, &"Kantine", Vector3(2.35, 0, 11.1)],
	[ThrownItem.Kind.MUG, &"Kantine", Vector3(6.3, 0, 11.0)],
]
const ALWAYS := [ThrownItem.Kind.SCREWDRIVER, &"Werkplaats", Vector3(3.35, 0, 0.08)]
const CHANCE := 0.75
## Op elk bureau ligt iets, op deze plek van het blad.
const DESK_PLACE := Vector3(0.7, 0, 0.32)
const DESK_KINDS: Array[ThrownItem.Kind] = [ThrownItem.Kind.MUG, ThrownItem.Kind.STAPLER, ThrownItem.Kind.MUG, ThrownItem.Kind.SCISSORS,
		ThrownItem.Kind.STAPLER, ThrownItem.Kind.MUG]


func _ready() -> void:
	# De meubels moeten eerst in de physics staan.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_put(ALWAYS[0], ALWAYS[2])
	for place in PLACES:
		if randf() < CHANCE:
			_put(place[0], place[2])
	var desks := get_tree().get_nodes_in_group("workstations")
	desks.shuffle()
	for i in desks.size():
		_put(DESK_KINDS[i % DESK_KINDS.size()], (desks[i] as Node3D).to_global(DESK_PLACE))
	var knife := owner_level().get_node_or_null(KNIFE) as Node3D
	if knife != null:
		knife.visible = false
		_lay(ThrownItem.Kind.CAKE_KNIFE, knife.global_position)


func owner_level() -> Node:
	return get_parent().get_parent()


## Op wat er op die plek staat: een blad, een kast of een tafel.
func _put(kind: ThrownItem.Kind, at: Vector3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.3, at + Vector3.UP * 0.02, 1 | 4)
	var hit := (get_parent() as Node3D if get_parent() is Node3D else owner_level() as Node3D) \
			.get_world_3d().direct_space_state.intersect_ray(ray)
	_lay(kind, hit["position"] if not hit.is_empty() else at)


func _lay(kind: ThrownItem.Kind, at: Vector3) -> void:
	var item := ThrownItem.make(owner_level(), kind, at)
	item.lie_still(at, randf() * TAU)
