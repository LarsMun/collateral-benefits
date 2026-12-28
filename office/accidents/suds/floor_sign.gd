class_name FloorSign
extends Sabotage
## Het waarschuwingsbord "glad". Er is er één. Het staat bij de toiletten; ligt er
## sop, dan zet de schoonmaker het erbij (zie SudsBucket). Bij een plas met bord
## loopt iedereen voorzichtig, dus is het weghalen wel degelijk sabotage.
## Hangt onder het bord zelf. Groep: "floor_signs".

const BOARD := ^"Floor/Rooms/Toiletten/Furniture/WetFloorSign"
## Tot zo ver van het midden van een plas hoort het bord erbij.
const REACH := 3.0
## Waar het hangt als de schoonmaker het draagt, gezien vanaf hem.
const CARRY := Vector3(-0.36, 0.38, 0.05)

## De schoonmaker die ermee loopt, of null.
var carrier: Person
## Heeft de speler het deze ronde al eens weggehaald?
var was_taken: bool = false

var _home: Transform3D

@onready var _board: Node3D = get_parent()


## Maakt het bord in dit level bruikbaar. Null als er geen staat.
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


## Zet het neer op de vloer, met de voorkant naar `toward`.
func put_down(point: Vector3, toward: Vector3) -> void:
	carrier = null
	var offset := toward - point
	var angle := atan2(offset.x, offset.z) if Vector2(offset.x, offset.z).length() > 0.05 else 0.0
	_board.global_transform = Transform3D(Basis(Vector3.UP, angle), Vector3(point.x, _home.origin.y, point.z))
	_board.visible = true
	_board.reset_physics_interpolation()
	Sfx.play(self, &"clang", point, -18.0, 1.6)


## Terug op zijn vaste plek. Was het zoek, dan is dit een nieuw.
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
