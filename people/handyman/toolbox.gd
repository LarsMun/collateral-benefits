class_name Toolbox
extends Node3D
## The handyman's toolbox, with the wrench. If he carries it,
## the wrench is in his Items; if the box is put down, it is in the box.
## If the carrier drops out or disappears, the box stays behind at the last
## walkable place. So the wrench can always be reached.

signal picked_up(person: Person)
signal put_down
signal wrench_taken(by: Node3D)

const TOOL := &"wrench"
const SCENE_PATH := "res://people/handyman/toolbox.tscn"
## From palm to bottom.
const HANG := 0.37
const DROP_TIME := 0.25
## This far off the floor the carrier can no longer be trusted.
const MAX_HEIGHT := 0.4

## Only when it is put down.
var has_wrench: bool = true
var carrier: Person

## Last place where the carrier walked normally on the floor.
var _safe: Vector3
var _map: RID
var _fall: Tween

@onready var _wrench: Node3D = $Wrench


## Puts a box in the level and hands it to someone.
static func give_to(person: Person) -> Toolbox:
	var box: Toolbox = (load(SCENE_PATH) as PackedScene).instantiate()
	person.get_parent().add_child(box)
	box.pick_up(person)
	return box


func _ready() -> void:
	add_to_group("toolboxes")
	add_to_group(Items.SOURCES)


## The wrench can always be got from the box, see Items.can_be_got.
func provides(item: StringName) -> bool:
	return item == TOOL


func is_carried() -> bool:
	return carrier != null


## Is the wrench in it, or does the carrier still have it?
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


## Puts the box down at a point on the floor.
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
		if get_tree().current_scene != null: # not yet while loading
			Sfx.play(self, &"clang", point, -16.0, 0.8)
	put_down.emit()


## Drops it next to the carrier, wherever he ended up.
func drop() -> void:
	if is_carried():
		put_at(free_place(_safe, [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD], 0.75), randf() * TAU)


## First place at `distance` from `center` that can be reached from there.
func free_place(center: Vector3, directions: Array[Vector3], distance: float) -> Vector3:
	for direction in directions:
		var place := center + direction * distance
		if _can_walk(center, place):
			return place
	return center


## The player has taken it out.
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
	# Hangs straight under the hand, whatever the arm does.
	var hand := carrier.global_transform.affine_inverse() * carrier.look.bone_position("Middle1.R")
	var place := carrier.get_global_transform_interpolated()
	global_position = place * hand + Vector3.DOWN * HANG
	global_rotation = Vector3(0, place.basis.get_euler().y + PI / 2.0, 0)
	visible = carrier.look.is_visible_in_tree()


func _can_walk(from: Vector3, to: Vector3) -> bool:
	if NavigationServer3D.map_get_regions(_map).is_empty():
		return true # room without navigation
	var path := NavigationServer3D.map_get_path(_map, from, to, true)
	if path.is_empty() or Vector2(path[-1].x - to.x, path[-1].z - to.z).length() > 0.2:
		return false
	var length := 0.0
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return length < from.distance_to(to) + 0.6 # not around a wall
