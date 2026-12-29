class_name FloorSign
extends Sabotage
## The "slippery" warning sign. There is one. It stands by the toilets; if there is
## soap on the floor, the cleaner puts it next to it (see SudsBucket). At a puddle with a sign
## everyone walks carefully, so taking it away really is sabotage.
## Hangs under the sign itself. Group: "floor_signs".

const BOARD := ^"Floor/Rooms/Toilets/Furniture/WetFloorSign"
## Up to this far from the middle of a puddle the sign belongs to it.
const REACH := 3.0
## Where it hangs when the cleaner carries it, seen from him.
const CARRY := Vector3(-0.36, 0.38, 0.05)

## The cleaner walking with it, or null.
var carrier: Person
## Has the player already taken it away once this round?
var was_taken: bool = false

var _home: Transform3D

@onready var _board: Node3D = get_parent()


## Makes the sign in this level usable. Null if there is none.
static func place(level: Node) -> FloorSign:
	var board := level.get_node_or_null(BOARD)
	if board == null:
		return null
	var sign_board := FloorSign.new()
	sign_board.name = "FloorSign"
	board.add_child(sign_board)
	return sign_board


func _ready() -> void:
	super()
	add_to_group("floor_signs")
	label = "ACTION_SIGN"
	work_time = 0.6
	position.y = 0.4
	_home = _board.global_transform


func is_standing() -> bool:
	return not is_done and carrier == null


func is_at_home() -> bool:
	return is_standing() and _board.global_position.distance_to(_home.origin) < 0.1


func can_perform() -> bool:
	return is_standing()


func perform(actor: Node3D) -> bool:
	if not super(actor):
		return false
	was_taken = true
	_board.visible = false
	return true


func pick_up(person: Person) -> void:
	if is_standing():
		carrier = person


## Puts it down on the floor, with the front facing `toward`.
func put_down(point: Vector3, toward: Vector3) -> void:
	carrier = null
	var offset := toward - point
	var angle := atan2(offset.x, offset.z) if Vector2(offset.x, offset.z).length() > 0.05 else 0.0
	_board.global_transform = Transform3D(Basis(Vector3.UP, angle), Vector3(point.x, _home.origin.y, point.z))
	_board.visible = true
	_board.reset_physics_interpolation()
	Sfx.play(self, &"clang", point, -18.0, 1.6)


## Back at its fixed spot. If it was lost, this is a new one.
func return_home() -> void:
	carrier = null
	restore()
	_board.global_transform = _home
	_board.visible = true
	_board.reset_physics_interpolation()


func _process(_delta: float) -> void:
	if carrier == null:
		return
	if not is_instance_valid(carrier):
		return_home()
	elif carrier.health.is_dead:
		put_down(carrier.global_position + carrier.global_basis.x * 0.7, carrier.global_position)
	else:
		_board.global_transform = carrier.get_global_transform_interpolated().orthonormalized() \
				* Transform3D(Basis(Vector3.UP, PI / 2.0), CARRY)
		_board.visible = carrier.look.is_visible_in_tree()
