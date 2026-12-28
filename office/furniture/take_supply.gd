class_name TakeSupply
extends Sabotage
## Een voorwerp van een ander meenemen. Er staat er altijd één: heeft niemand
## hem meer, dan is er weer een nieuw zodra de speler niet in de ruimte is.

const CHECK_TIME := 0.5

## Naam uit Items.
@export var item: StringName
## Wat er verdwijnt als je hem pakt.
@export var model: Node3D

var _check_left: float = CHECK_TIME


## Zet een fles of doos neer op `at`, met het pakken eraan vast.
static func place(parent: Node3D, new_item: StringName, new_label: String, at: Vector3, new_model: Node3D) -> TakeSupply:
	var supply := TakeSupply.new()
	supply.name = "Take" + String(new_item).to_pascal_case()
	supply.item = new_item
	supply.label = new_label
	supply.model = new_model
	supply.position = at
	supply.add_child(new_model)
	parent.add_child(supply)
	return supply


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	Items.of(actor).add(item)
	model.visible = false
	return true


func restore() -> void:
	super()
	model.visible = true


func _physics_process(delta: float) -> void:
	if not is_done:
		return
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_TIME
	if not _is_carried() and not _is_player_near():
		restore()


func _is_carried() -> bool:
	for group: StringName in [&"player", &"people"]:
		for someone in get_tree().get_nodes_in_group(group):
			var items := someone.get_node_or_null("Items") as Items
			if items != null and items.has(item):
				return true
	return false


func _is_player_near() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var room := OfficeRoom.at(get_tree(), global_position)
	return player != null and room != null and room.contains(player.global_position)
