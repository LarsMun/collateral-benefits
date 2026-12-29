class_name Footsteps
extends Node
## Footsteps of a CharacterBody3D, at the moment a foot comes down and
## with the sound of the floor underneath. Hang this under it.
##
## Your own recordings? Put them in audio/steps/ as tile_1.wav and so on, VARIANTS
## of them per kind of floor.

const FOLDER := "res://audio/steps/%s_%d.wav"
const VARIANTS := 8
## Kind of floor per room. Whatever is not listed (including the corridor) is carpet.
const FLOORS: Dictionary[StringName, StringName] = {
	&"Canteen": &"tile",
	&"Toilets": &"tile",
	&"CopyRoom": &"vinyl",
	&"ServerRoom": &"metal",
	&"SmokingBalcony": &"concrete",
	&"Workshop": &"concrete",
}
## Carpet swallows a lot, tiles echo.
const VOLUME: Dictionary[StringName, float] = {
	&"carpet": -3.0, &"tile": -2.0, &"vinyl": -1.0, &"metal": 0.0, &"concrete": -1.0, &"wet": 0.0,
}
## A foot cannot come down faster than this.
const MIN_TIME := 0.17

## Only for those without legs: one step per distance covered.
@export var stride: float = 1.5
@export var volume_db: float = -8.0
@export var pitch: float = 1.0

static var _streams: Dictionary[StringName, Array] = {}

var _walked: float = 0.0
var _since: float = 1.0
## Front foot: how far left is ahead of right, and whether that increased.
var _spread: float = 0.0
var _was_growing: bool = false
var _last: int = -1

@onready var _body: CharacterBody3D = get_parent()


func _physics_process(delta: float) -> void:
	_since += delta
	var speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	if speed < 0.25:
		_walked = 0.0
		return
	var look := _body.get(&"look") as CharacterLook
	if look != null and look._skeleton != null:
		if _has_landed(look) and _since >= MIN_TIME:
			step(speed)
		return
	_walked += speed * delta
	if _walked >= stride:
		_walked = 0.0
		step(speed)


## The front foot comes down at the moment the feet are furthest apart.
func _has_landed(look: CharacterLook) -> bool:
	var way := Vector3(_body.velocity.x, 0.0, _body.velocity.z).normalized()
	var spread := (look.bone_position("Foot.L") - look.bone_position("Foot.R")).dot(way)
	var is_growing := spread > _spread
	var has_turned := is_growing != _was_growing and absf(spread) > 0.12 and (spread > 0.0) == _was_growing
	_spread = spread
	_was_growing = is_growing
	return has_turned


func step(speed: float) -> void:
	_since = 0.0
	var kind := floor_at(_body.get_tree(), _body.global_position)
	var haste := clampf((speed - 1.5) / 1.6, 0.0, 1.0)
	Sfx.play_stream(self, _pick(kind), _body.global_position,
			volume_db + VOLUME[kind] + haste * 4.0 + randf_range(-1.5, 1.0), pitch * (1.0 + haste * 0.05))


## What someone walks on: wet goes before the floor of the room.
static func floor_at(tree: SceneTree, point: Vector3) -> StringName:
	for puddle: Node3D in tree.get_nodes_in_group("suds_puddles"):
		if Vector2(puddle.global_position.x - point.x, puddle.global_position.z - point.z).length() < 1.0:
			return &"wet"
	for stain: Stain in tree.get_nodes_in_group("stains"):
		if stain.is_wet and stain.size > 0.2 and stain.global_position.distance_to(point) < stain.size + 0.1:
			return &"wet"
	var room := OfficeRoom.at(tree, point)
	return FLOORS.get(room.name, &"carpet") if room != null else &"carpet"


## Never the same one twice in a row.
func _pick(kind: StringName) -> AudioStream:
	if not _streams.has(kind):
		var all: Array[AudioStream] = []
		for i in VARIANTS:
			all.append(load(FOLDER % [kind, i + 1]))
		_streams[kind] = all
	var index := randi_range(0, VARIANTS - 2)
	if index >= _last and _last >= 0:
		index += 1
	_last = index
	return _streams[kind][index]
