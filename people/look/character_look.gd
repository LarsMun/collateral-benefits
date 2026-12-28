class_name CharacterLook
extends Node3D
## Toont een Appearance en speelt de bewegingen. Oorsprong op de vloer, kijkt
## naar -Z. Bij SIT en TYPE ligt de oorsprong midden onder de zitting (0,48 m).

## Een eenmalige actie is klaar. Daarna gaat hij vanzelf naar IDLE, behalve DEAD.
signal action_finished(action: Action)
## Na go_limp ligt het lichaam stil. Zet de Person in de ontvanger zelf (dus meteen,
## niet uitgesteld) op `position` met rotation.y = `angle`: dan ligt hij ten opzichte
## van de Person zoals bij de animatie DEAD, en het lichaam verspringt niet.
signal settled(position: Vector3, angle: float)

enum Action { IDLE, WALK, RUN, SIT, TYPE, TALK, DRINK, STARTLE, SLIP, INTERACT, DEAD, HURRY, REPAIR, REPAIR_HIGH, STAGGER }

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
	Action.STAGGER: &"stagger_back",
}
const SEATED: Array[Action] = [Action.SIT, Action.TYPE]
const ONE_SHOTS: Array[Action] = [Action.STARTLE, Action.SLIP, Action.INTERACT, Action.STAGGER]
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
## Vanaf hier krabbelt hij bij SLIP overeind.
const GET_UP_FROM := 1.4
## Bewegingen op de plaats: ieder heeft zijn eigen tempo.
const OWN_PACE: Array[Action] = [Action.IDLE, Action.SIT, Action.TYPE, Action.TALK, Action.DRINK]
## De houding waarin hij na go_limp is blijven liggen.
const LIMP_CLIP := &"limp/pose"
## Wat hij kan verliezen bij het vallen: knoop, kans, gewicht.
const LOOSE: Dictionary[String, Array] = {
	"Clipboard": [1.0, 0.4], "Pencil": [1.0, 0.05], "Mug": [1.0, 0.35], "Screwdriver": [1.0, 0.2], "Glasses": [0.6, 0.05],
}

## Uiterlijk bij het laden. Leeg: niets te zien tot apply().
@export var appearance: Appearance

var action: Action = Action.IDLE
## Hij is of wordt slap (go_limp), tot recover of een andere actie.
var is_limp: bool = false

var _rig: Node3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _mug: Node3D
var _screwdriver: Node3D
var _clipboard: Array[Node3D] = []
var _resize: Tween
var _ragdoll: Ragdoll
var _language: BodyLanguage
var _pace: float = randf_range(0.88, 1.12)
var _head_parts: Array[Node3D] = []
var _has_head: bool = true
## Een Finisher is bezig: go_limp wacht tot die klaar is.
var _is_held: bool = false
var _held_push: Array[Vector3] = []


func _ready() -> void:
	add_child(BloodySoles.new())
	if appearance != null and _rig == null:
		apply(appearance)


## Bouwt het personage opnieuw op en gaat verder met de huidige actie.
func apply(new_appearance: Appearance) -> void:
	appearance = new_appearance
	if _ragdoll != null:
		_ragdoll.free()
		_ragdoll = null
	is_limp = false
	_has_head = true
	_head_parts.clear()
	if _rig != null:
		_rig.free()
	_clipboard.clear()
	_screwdriver = null
	_build_rig()

	var model := appearance.model
	_head_parts.append(_add_part(CharacterParts.entry(model, "heads", appearance.head)))
	_add_part(CharacterParts.entry(model, "tops", appearance.top))
	_add_part(CharacterParts.entry(model, "legs", appearance.legs))
	_add_part(CharacterParts.entry(model, "shoes", appearance.shoes))
	if appearance.has_moustache and appearance.can_have_moustache():
		_head_parts.append(_add_part(CharacterParts.MODELS[model]["moustache"]))
	for item in AccessoryBuilder.for_look(appearance):
		var node := _attach(item)
		if item["bone"] == "Head":
			_head_parts.append(node)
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
		# Een ongeval kan er zijn eigen beweging overheen spelen; die houdt zijn tijd.
		var is_own := String(_player.current_animation).begins_with(CLIPS[action])
		_player.speed_scale = _own_speed(speed) if is_own else speed
		return
	var was_limp := is_limp
	if is_limp:
		_stop_falling()
		is_limp = false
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
	elif was_limp:
		_start(new_action, speed, SEAT_BLEND)
	else:
		_start(new_action, speed, SEAT_BLEND if (new_action in SEATED) != (previous in SEATED) else BLEND)
	if not (new_action == Action.DEAD and previous in SEATED):
		_fit_height()


## Alle spieren los: het lichaam valt met echte physics, vanuit deze houding en met
## de snelheid die hij had. `push` in m/s, `at` in de wereld. Daarna komt settled.
func go_limp(push: Vector3, at: Vector3) -> void:
	if _is_held:
		_held_push = [push, at]
		return
	if _player == null or not is_inside_tree():
		play(Action.DEAD)
		return
	if is_limp:
		if _ragdoll != null:
			_ragdoll._kick(push, at, Vector3.ZERO, {})
		return
	var seated := action in SEATED
	if _resize != null:
		_resize.kill()
	var motion := _bone_speeds()
	var walker := get_parent() as CharacterBody3D
	var carried := walker.velocity if walker != null else Vector3.ZERO
	_lose_items(carried + push * 0.5)
	is_limp = true
	action = Action.DEAD
	_player.stop(true)
	_language.active = false
	_ragdoll = Ragdoll.start(self, push, at, carried, motion, seated, _has_head)
	_ragdoll.rested.connect(_on_ragdoll_rest)


## Valt hij nu nog? Pas daarna mag iemand anders het lichaam verplaatsen.
func is_falling() -> bool:
	return _ragdoll != null or _is_held


## Terug naar de animatie: hij krabbelt overeind, in `blend` seconden vanuit de
## houding waarin hij lag. Zet de Person eerst op de plek uit settled.
func recover(blend: float = SEAT_BLEND) -> void:
	if not is_limp:
		return
	_stop_falling()
	is_limp = false
	action = Action.SLIP
	_show_props()
	_play_clip(CLIPS[Action.SLIP], randf_range(0.9, 1.1), blend)
	_player.seek(GET_UP_FROM)
	_fit_height()


## Waar het lichaam nu ligt (de heupen). De Person zelf blijft tot settled staan.
func body_position() -> Vector3:
	return bone_position("Hips")


## Korte ruk van romp en hoofd door een klap, bovenop wat hij doet. Kracht 1 is gewoon.
func flinch(direction: Vector3, strength: float = 1.0) -> void:
	if _language != null and not is_limp:
		_language.jerk(direction, strength)


## Twee stappen wankelen, de kant van de klap op. Blijft op de plaats; wie hem echt
## achteruit wil, verplaatst de Person zelf. Zittend is het alleen een ruk.
func stagger(direction: Vector3) -> void:
	if _player == null or is_limp or action == Action.DEAD:
		return
	flinch(direction, 0.6)
	if action in SEATED:
		return
	action = Action.STAGGER
	_show_props()
	var local := global_basis.orthonormalized().inverse() * direction
	_play_clip(GestureClips.stagger_for(local), randf_range(0.9, 1.25), 0.08)
	_fit_height()


## Steekt iets in een bot. `node` staat in rusthouding (zie AccessoryBuilder).
func stick(bone: String, node: Node3D) -> void:
	var attachment := BoneAttachment3D.new()
	_skeleton.add_child(attachment)
	attachment.bone_name = bone
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))
	node.transform = rest.affine_inverse() * CharacterParts.placement(appearance.model).affine_inverse() * node.transform
	attachment.add_child(node)
	if bone == "Head":
		_head_parts.append(attachment)


## Het hoofd gaat er los af, met haar, bril en pet. Geeft het hoofd terug, of null.
func behead(velocity: Vector3) -> LooseItem:
	if not _has_head or _player == null:
		return null
	_has_head = false
	var bone := _skeleton.find_bone("Head")
	var place := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
	var in_rest := place * _skeleton.get_bone_global_rest(bone).affine_inverse()
	var parts: Array[Array] = []
	for part in _head_parts:
		if not is_instance_valid(part) or not part.visible:
			continue
		var meshes := part.find_children("*", "MeshInstance3D", true, false)
		if part is MeshInstance3D:
			meshes.append(part)
		for mesh: MeshInstance3D in meshes:
			var materials: Array[Material] = []
			for i in mesh.mesh.get_surface_count():
				materials.append(mesh.get_active_material(i))
			parts.append([mesh.mesh, in_rest if mesh.skin != null else mesh.global_transform, materials])
		part.hide()
	var spin := Vector3.UP.cross(velocity).normalized() * randf_range(6.0, 13.0) + Vector3(0, randf_range(-6, 6), 0)
	var head := LooseItem.drop(_ground(), parts, velocity, spin, 4.0, 0.105)
	var stump := MeshInstance3D.new()
	stump.mesh = Finisher.stump_mesh()
	var neck := CharacterParts.placement(appearance.model) * _skeleton.get_bone_global_rest(_skeleton.find_bone("Neck")).origin
	stump.position = neck + Vector3(0, 0.045, 0.005)
	stick("Neck", stump)
	return head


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
	_language = BodyLanguage.new()
	_language.look = self
	_skeleton.add_child(_language)
	_player = AnimationPlayer.new()
	_player.name = "AnimationPlayer"
	_rig.add_child(_player)
	_player.add_animation_library(&"", OfficeClips.library(appearance.model))
	_player.animation_finished.connect(_on_animation_finished)


func _add_part(part: Dictionary) -> MeshInstance3D:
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
	return node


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
	_language.active = not is_limp
	if new_action == Action.DEAD and is_limp:
		_play_clip(LIMP_CLIP, 1.0, blend)
		return
	var clip: StringName = CLIPS[new_action]
	if appearance.has_clipboard and _player.has_animation(clip + "_clipboard"):
		clip = clip + "_clipboard"
	_play_clip(clip, _own_speed(speed), blend)
	if new_action not in ONE_SHOTS and new_action != Action.DEAD:
		# Niet iedereen in de maat.
		_player.seek(randf() * _player.current_animation_length)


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


func _own_speed(speed: float) -> float:
	return speed * _pace if action in OWN_PACE else speed


# --- Slap ---

## Snelheid van elk bot in de lopende animatie, zodat een zwaaiende arm doorzwaait.
func _bone_speeds() -> Dictionary:
	const STEP := 1.0 / 60.0
	if not _player.is_playing():
		return {}
	var before := {}
	for part: Dictionary in Ragdoll.PARTS:
		before[part["bone"]] = bone_position(part["bone"])
	_player.advance(STEP)
	var result := {}
	for bone: String in before:
		result[bone] = (bone_position(bone) - before[bone]) / STEP
	return result


func _lose_items(velocity: Vector3) -> void:
	for id: String in LOOSE:
		var holder := _skeleton.get_node_or_null(id)
		if holder == null:
			continue
		var item: MeshInstance3D = holder.get_child(0)
		if not item.visible or not holder.visible or randf() > LOOSE[id][0]:
			continue
		var toss := velocity * randf_range(0.6, 1.2) + Vector3(randf_range(-0.7, 0.7), randf_range(0.6, 1.8), randf_range(-0.7, 0.7))
		var spin := Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
		LooseItem.drop(_ground(), [[item.mesh, item.global_transform, []]], toss, spin, LOOSE[id][1])
		item.hide()


## Waar losse spullen onder komen te hangen: naast de Person, niet eronder.
func _ground() -> Node:
	return Gore.ground_of(self)


func _stop_falling() -> void:
	if _ragdoll != null:
		_ragdoll.stop(true)


func _on_ragdoll_rest(in_air: bool) -> void:
	var ragdoll := _ragdoll
	_ragdoll = null
	var place := _resting_place()
	settled.emit(place.origin, place.basis.get_euler().y)
	# Opnieuw, want de Person kan net verplaatst zijn.
	ragdoll.pose_bones(false)
	ragdoll.queue_free()
	_keep_pose()
	_player.play(LIMP_CLIP)
	_player.advance(0.0)
	if in_air:
		# Hij hing nog in de lucht: dan maar de gewone houding.
		_set_limp_clip(_player.get_animation(&"dead"))
		_player.play(&"dead", 0.25)
		_player.seek(_player.current_animation_length - 0.02)


## Plek voor de Person waarbij de animatie DEAD het beste over dit lichaam valt.
func _resting_place() -> Transform3D:
	var dead := OfficeClips.lying(appearance.model)
	var size := _rig.scale
	var hips := bone_position("Hips")
	var along := bone_position("Head") - (bone_position("Foot.L") + bone_position("Foot.R")) / 2.0
	along.y = 0.0
	if along.length() < 0.35: # opgerold: ga af op de romp
		along = bone_position("Head") - hips
	var lying: Vector3 = (dead["head"] - dead["feet"]) * size
	var angle := atan2(along.x, along.z) - atan2(lying.x, lying.z)
	var turn := Basis(Vector3.UP, wrapf(angle, -PI, PI))
	var origin := hips - turn * ((dead["hips"] as Vector3) * size)
	return Transform3D(turn, Vector3(origin.x, global_position.y, origin.z))


## Legt de houding van nu vast als animatie, zodat alles wat met de speler van de
## animaties werkt (slepen, bijkomen) er gewoon vanaf en naartoe kan.
func _keep_pose() -> void:
	var model := _player.get_animation(&"dead")
	var pose := Animation.new()
	pose.length = 0.1
	for track in model.get_track_count():
		var bone := _skeleton.find_bone(String(model.track_get_path(track).get_concatenated_subnames()))
		if bone < 0:
			continue
		var added := pose.add_track(model.track_get_type(track))
		pose.track_set_path(added, model.track_get_path(track))
		match model.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				pose.position_track_insert_key(added, 0.0, _skeleton.get_bone_pose_position(bone))
			Animation.TYPE_ROTATION_3D:
				pose.rotation_track_insert_key(added, 0.0, _skeleton.get_bone_pose_rotation(bone))
			Animation.TYPE_SCALE_3D:
				pose.scale_track_insert_key(added, 0.0, _skeleton.get_bone_pose_scale(bone))
	_set_limp_clip(pose)


func _set_limp_clip(pose: Animation) -> void:
	if _player.has_animation_library(&"limp"):
		_player.remove_animation_library(&"limp")
	var library := AnimationLibrary.new()
	library.add_animation(&"pose", pose)
	_player.add_animation_library(&"limp", library)


## Voor Finisher: houdt go_limp tegen tot release_limp.
func hold_limp() -> void:
	_is_held = true
	_held_push.clear()


func release_limp(push: Vector3, at: Vector3) -> void:
	_is_held = false
	go_limp(push, at)
