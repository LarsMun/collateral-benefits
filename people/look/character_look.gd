class_name CharacterLook
extends Node3D
## Toont een Appearance en speelt de bewegingen. Oorsprong op de vloer, kijkt
## naar -Z. Bij SIT en TYPE ligt de oorsprong midden onder de zitting (0,48 m).

## Een eenmalige actie is klaar. Daarna gaat hij vanzelf naar IDLE, behalve DEAD.
signal action_finished(action: Action)

enum Action { IDLE, WALK, RUN, SIT, TYPE, TALK, DRINK, STARTLE, SLIP, INTERACT, DEAD, HURRY, REPAIR, REPAIR_HIGH }

const CLIPS: Dictionary = {
	Action.IDLE: &"idle",
	Action.WALK: &"walk",
	Action.RUN: &"run",
	Action.SIT: &"sit",
	Action.TYPE: &"type",
	Action.TALK: &"talk",
	Action.DRINK: &"drink",
	Action.STARTLE: &"startle",
	Action.SLIP: &"slip",
	Action.INTERACT: &"interact",
	Action.DEAD: &"dead",
	Action.HURRY: &"hurry",
	Action.REPAIR: &"repair",
	Action.REPAIR_HIGH: &"repair_high",
}
const SEATED: Array[Action] = [Action.SIT, Action.TYPE]
const ONE_SHOTS: Array[Action] = [Action.STARTLE, Action.SLIP, Action.INTERACT]
## Ruimte die een personage bij elke actie nodig heeft, om de oorsprong.
const REACH := AABB(Vector3(-1.2, -0.2, -1.2), Vector3(2.4, 2.4, 2.4))
## Loopsnelheid (m/s) waarbij de voeten bij `speed` 1 niet glijden.
const WALK_PACE := 1.35
const RUN_PACE := 2.9
const HURRY_PACE := 1.65
const BLEND := 0.2
const SEAT_BLEND := 0.35
## Tussen deze tijden (s) ligt hij bij SLIP op de grond.
const SLIP_DOWN := Vector2(0.45, 1.9)

## Uiterlijk bij het laden. Leeg: niets te zien tot apply().
@export var appearance: Appearance

var action: Action = Action.IDLE

var _rig: Node3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _mug: Node3D
var _screwdriver: Node3D
var _clipboard: Array[Node3D] = []
var _resize: Tween


func _ready() -> void:
	if appearance != null and _rig == null:
		apply(appearance)


## Bouwt het personage opnieuw op en gaat verder met de huidige actie.
func apply(new_appearance: Appearance) -> void:
	appearance = new_appearance
	if _rig != null:
		_rig.free()
	_clipboard.clear()
	_screwdriver = null
	_build_rig()

	var model := appearance.model
	_add_part(CharacterParts.entry(model, "heads", appearance.head))
	_add_part(CharacterParts.entry(model, "tops", appearance.top))
	_add_part(CharacterParts.entry(model, "legs", appearance.legs))
	_add_part(CharacterParts.entry(model, "shoes", appearance.shoes))
	if appearance.has_moustache and appearance.can_have_moustache():
		_add_part(CharacterParts.MODELS[model]["moustache"])
	for item in AccessoryBuilder.for_look(appearance):
		var node := _attach(item)
		if item["id"] in [&"clipboard", &"pencil"]:
			_clipboard.append(node)
		elif item["id"] == &"screwdriver":
			_screwdriver = node
	_mug = _attach(AccessoryBuilder.mug(appearance))

	_rig.scale = _scale_for(action)
	_start(action, 1.0, 0.0)


func play(new_action: Action, speed: float = 1.0) -> void:
	if _player == null:
		action = new_action
		return
	if new_action == action and new_action not in ONE_SHOTS:
		_player.speed_scale = speed
		return
	var previous := action
	var lying := previous == Action.SLIP and _player.current_animation_position > SLIP_DOWN.x \
			and _player.current_animation_position < SLIP_DOWN.y
	action = new_action

	if new_action == Action.DEAD and lying:
		# Hij ligt al: niet eerst overeind om opnieuw te vallen.
		_start(new_action, speed, BLEND)
		_player.seek(_player.current_animation_length - 0.02)
	elif new_action == Action.DEAD and previous in SEATED:
		_show_props()
		_play_clip(&"dead_seated", speed, BLEND)
	else:
		_start(new_action, speed, SEAT_BLEND if (new_action in SEATED) != (previous in SEATED) else BLEND)
	if not (new_action == Action.DEAD and previous in SEATED):
		_fit_height()


## Speelt er nog een eenmalige actie (schrikken, uitglijden, pakken)?
func is_busy() -> bool:
	return action in ONE_SHOTS


## Duur van een actie in seconden op snelheid 1. Bij een herhaling: één ronde.
func duration(of_action: Action) -> float:
	return _player.get_animation(CLIPS[of_action]).length


## Plek van een bot in de wereld, bijvoorbeeld "Head" voor een spreekballon.
func bone_position(bone_name: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name)).origin


func _build_rig() -> void:
	# De namen volgen het modelbestand: de animaties zoeken CharacterArmature/Skeleton3D.
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	var armature := Node3D.new()
	armature.name = "CharacterArmature"
	armature.transform = CharacterParts.placement(appearance.model)
	_rig.add_child(armature)
	_skeleton = CharacterParts.new_skeleton(appearance.model)
	armature.add_child(_skeleton)
	_player = AnimationPlayer.new()
	_player.name = "AnimationPlayer"
	_rig.add_child(_player)
	_player.add_animation_library(&"", OfficeClips.library(appearance.model))
	_player.animation_finished.connect(_on_animation_finished)


func _add_part(part: Dictionary) -> void:
	var node := MeshInstance3D.new()
	node.name = part["mesh"]
	node.mesh = CharacterParts.mesh_of(appearance.model, part)
	node.skin = CharacterParts.skin_of(appearance.model, part)
	_skeleton.add_child(node)
	node.skeleton = NodePath("..")
	# Ruime vaste doos: de berekende doos van dit skelet klopt niet, waardoor
	# hoofden aan de schermrand verdwenen.
	node.custom_aabb = CharacterParts.placement(appearance.model).affine_inverse() * REACH
	for i in node.mesh.get_surface_count():
		var slot := CharacterParts.slot_of(part, node.mesh.surface_get_material(i).resource_name)
		node.set_surface_override_material(i, CharacterParts.material(appearance.color_of(slot)))


## Hangt een accessoire dat in rusthouding is gebouwd aan zijn bot.
func _attach(item: Dictionary) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = String(item["id"]).capitalize()
	_skeleton.add_child(attachment)
	attachment.bone_name = item["bone"]
	var node := MeshInstance3D.new()
	node.mesh = item["mesh"]
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(item["bone"]))
	node.transform = rest.affine_inverse() * CharacterParts.placement(appearance.model).affine_inverse()
	attachment.add_child(node)
	return attachment


func _start(new_action: Action, speed: float, blend: float) -> void:
	_show_props()
	var clip: StringName = CLIPS[new_action]
	if appearance.has_clipboard and _player.has_animation(clip + "_clipboard"):
		clip = clip + "_clipboard"
	_play_clip(clip, speed, blend)
	if new_action not in ONE_SHOTS and new_action != Action.DEAD:
		# Niet iedereen in de maat.
		_player.seek(fmod(float(get_instance_id() % 997) * 0.137, _player.current_animation_length))


func _play_clip(clip: StringName, speed: float, blend: float) -> void:
	_player.speed_scale = speed
	if _player.current_animation == clip:
		_player.stop(true)
	_player.play(clip, blend)


func _show_props() -> void:
	_mug.visible = action == Action.DRINK
	if _screwdriver != null:
		_screwdriver.visible = action in [Action.REPAIR, Action.REPAIR_HIGH]
	for node in _clipboard:
		node.visible = action not in [Action.TYPE, Action.SIT, Action.DRINK, Action.TALK, Action.DEAD]


## Zittend krijgt iedereen dezelfde lengte: stoelen en bureaus zijn even hoog.
func _scale_for(of_action: Action) -> Vector3:
	var height := 1.0 if of_action in SEATED else appearance.height_factor
	var width := appearance.build_factor * lerpf(1.0, height, 0.5)
	return Vector3(width, height, lerpf(1.0, width, 0.6) if of_action in SEATED else width)


func _fit_height() -> void:
	if _resize != null:
		_resize.kill()
	var target := _scale_for(action)
	if _rig.scale.is_equal_approx(target) or not is_inside_tree():
		_rig.scale = target
		return
	_resize = create_tween()
	_resize.tween_property(_rig, "scale", target, SEAT_BLEND)


func _on_animation_finished(_clip: StringName) -> void:
	var finished := action
	if finished in ONE_SHOTS:
		play(Action.IDLE)
	action_finished.emit(finished)
