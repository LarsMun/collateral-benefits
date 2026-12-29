class_name TakePanelKey
extends Sabotage
## The panel key from the security key cabinet. There is a spare: if
## nobody has it any more, another one hangs there as soon as the player is not looking.

const ITEM := &"panel_key"
const CABINET := ^"Floor/Rooms/Security/Decor/KeyCabinet"
## The hook at the bottom left. The cabinet hangs on the wall, so the spot sticks out a bit.
const PLACE := Vector3(-0.05, -0.05, 0.12)
const CHECK_TIME := 0.5

var _check_left: float = CHECK_TIME
var _model: MeshInstance3D


## Hangs up the key. Does nothing in a level without a key cabinet.
static func place(level: Node) -> TakePanelKey:
	var cabinet := level.get_node_or_null(CABINET)
	if cabinet == null:
		return null
	var key := TakePanelKey.new()
	key.name = "PanelKey"
	cabinet.add_child(key)
	return key


func _ready() -> void:
	super()
	label = "ACTION_TAKE_PANEL_KEY"
	work_time = 1.0
	position = PLACE
	_build()


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	Items.of(actor).add(ITEM)
	_model.visible = false
	return true


func restore() -> void:
	super()
	_model.visible = true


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


## Bigger than the rest, with a label: people keep losing the one for the copier.
func _build() -> void:
	var builder := FurnitureBuilder.new()
	builder.box("accent_mustard", Vector3(0.1, 0.13, 0.012), Vector3(0, 0.05, 0), 0.004)
	builder.cylinder("brass", 0.03, 0.012, Vector3(0, -0.05, 0.004), 0.003, 14, Vector3(90, 0, 0))
	builder.box("brass", Vector3(0.018, 0.14, 0.01), Vector3(0, -0.13, 0.01), 0.002)
	builder.box("brass", Vector3(0.04, 0.016, 0.01), Vector3(0.018, -0.18, 0.01), 0.002)
	_model = MeshInstance3D.new()
	_model.mesh = builder.build()
	add_child(_model)
