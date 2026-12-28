class_name TakeGasSpring
extends Sabotage
## De afgekeurde gasveer uit de bak halen. Er ligt er altijd één: heeft niemand
## hem meer, dan is er weer een afgekeurd zodra de speler niet kijkt.

const ITEM := &"gas_spring"
const CHECK_TIME := 0.5

## Wat er verdwijnt als je hem pakt.
@export var model: Node3D

var _check_left: float = CHECK_TIME


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	Items.of(actor).add(ITEM)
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
			if items != null and items.has(ITEM):
				return true
	return false


func _is_player_near() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var room := OfficeRoom.at(get_tree(), global_position)
	return player != null and room != null and room.contains(player.global_position)
