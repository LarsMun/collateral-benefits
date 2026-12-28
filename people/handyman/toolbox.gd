class_name Toolbox
extends Node3D
## De gereedschapskist van de klusjesman, met de steeksleutel. Draagt hij hem,
## dan zit de sleutel bij zijn Items; staat de kist neer, dan zit hij in de kist.
## Valt de drager uit of verdwijnt hij, dan blijft de kist achter op de laatste
## plek waar gelopen kon worden. De sleutel is dus altijd te bereiken.

signal picked_up(person: Person)
signal put_down
signal wrench_taken(by: Node3D)

const TOOL := &"wrench"
const SCENE_PATH := "res://people/handyman/toolbox.tscn"
## Van handpalm tot bodem.
const HANG := 0.37
const DROP_TIME := 0.25
## Zo ver van de vloer is de drager niet meer te vertrouwen.
const MAX_HEIGHT := 0.4

## Alleen als hij neerstaat.
var has_wrench: bool = true
var carrier: Person

## Laatste plek waar de drager gewoon op de vloer liep.
var _safe: Vector3
var _map: RID
var _fall: Tween

@onready var _wrench: Node3D = $Wrench


## Zet een kist in het level en geeft hem iemand in handen.
static func give_to(person: Person) -> Toolbox:
	var box: Toolbox = (load(SCENE_PATH) as PackedScene).instantiate()
	person.get_parent().add_child(box)
	box.pick_up(person)
	return box


func _ready() -> void:
	add_to_group("toolboxes")


func is_carried() -> bool:
	return carrier != null


## Zit de sleutel erin, of heeft de drager hem nog?
func still_has_wrench() -> bool:
	return Items.of(carrier).has(TOOL) if is_carried() else has_wrench


func pick_up(person: Person) -> void:
	if is_carried() or person.is_helpless():
		return
	if _fall != null:
		_fall.kill()
	carrier = person
	_safe = person.global_position
	_map = person.agent.get_navigation_map()
	if has_wrench:
		Items.of(person).add(TOOL)
	has_wrench = false
	person.knocked_out.connect(drop)
	person.health.died.connect(drop)
	person.tree_exiting.connect(drop)
	picked_up.emit(person)


## Zet de kist neer op een punt op de vloer.
func put_at(point: Vector3, yaw: float) -> void:
	if not is_carried():
		return
	var person := carrier
	carrier = null
	person.knocked_out.disconnect(drop)
	person.health.died.disconnect(drop)
	person.tree_exiting.disconnect(drop)
	var items := Items.of(person)
	has_wrench = items.has(TOOL)
	items.remove(TOOL)
	visible = true
	if is_inside_tree():
		global_rotation = Vector3(0, yaw, 0)
		_fall = create_tween()
		_fall.tween_property(self, "global_position", point, DROP_TIME) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		if get_tree().current_scene != null: # nog niet tijdens het laden
			Sfx.play(self, &"clang", point, -16.0, 0.8)
	put_down.emit()


## Laat hem naast de drager vallen, waar die ook gebleven is.
func drop() -> void:
	if is_carried():
		put_at(free_place(_safe, [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD], 0.75), randf() * TAU)


## Eerste plek op `distance` van `center` waar je vanaf daar kunt komen.
func free_place(center: Vector3, directions: Array[Vector3], distance: float) -> Vector3:
	for direction in directions:
		var place := center + direction * distance
		if _can_walk(center, place):
			return place
	return center


## De speler heeft hem eruit gehaald.
func take_wrench(actor: Node3D) -> void:
	has_wrench = false
	Items.of(actor).add(TOOL)
	wrench_taken.emit(actor)


func _physics_process(_delta: float) -> void:
	if not is_carried():
		return
	var at := carrier.global_position
	if carrier.is_hidden or absf(at.y - _safe.y) > MAX_HEIGHT:
		drop()
	elif carrier.is_on_floor() and _can_walk(at, at):
		_safe = at


func _process(_delta: float) -> void:
	_wrench.visible = still_has_wrench()
	if not is_carried():
		return
	# Hangt recht onder de hand, wat de arm ook doet.
	var hand := carrier.global_transform.affine_inverse() * carrier.look.bone_position("Middle1.R")
	var place := carrier.get_global_transform_interpolated()
	global_position = place * hand + Vector3.DOWN * HANG
	global_rotation = Vector3(0, place.basis.get_euler().y + PI / 2.0, 0)
	visible = carrier.look.is_visible_in_tree()


func _can_walk(from: Vector3, to: Vector3) -> bool:
	if NavigationServer3D.map_get_regions(_map).is_empty():
		return true # ruimte zonder looproutes
	var path := NavigationServer3D.map_get_path(_map, from, to, true)
	if path.is_empty() or Reach.flat_distance(path[-1], to) > 0.2:
		return false
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return length < from.distance_to(to) + 0.6 # niet achter een muur om
