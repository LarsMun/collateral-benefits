class_name TakeSupply
extends Sabotage
## Taking someone else's item. There is always one: if nobody
## has it any more, there is a new one as soon as the player is not in the room.

const CHECK_TIME := 0.5

## Name from Items.
@export var item: StringName
## What disappears when you take it.
@export var model: Node3D

var _check_left: float = CHECK_TIME


## Puts a bottle or box down at `at`, with the taking attached to it.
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


func _ready() -> void:
	super()
	add_to_group(Items.SOURCES)


## There is always one, see Items.can_be_got.
func provides(wanted: StringName) -> bool:
	return wanted == item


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
	var room := Room.at(get_tree(), global_position)
	return player != null and room != null and room.contains(player.global_position)
