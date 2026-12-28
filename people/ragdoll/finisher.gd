class_name Finisher
extends Node3D
## De afwerking van wie rechtstreeks gedood wordt met potlood of klembord: elke keer
## een andere, binnen een seconde, en daarna go_limp.
##
## Roep play aan vlak VOOR victim.receive_blow(blow): het lichaam wacht dan met
## vallen tot de afwerking klaar is. De dood zelf gaat via die Blow.

const PENCIL: Array[StringName] = [&"eye", &"neck", &"wall", &"chest"]
const BLADE: Array[StringName] = [&"eye", &"neck", &"chest", &"throat", &"behead"]
const BLUNT: Array[StringName] = [&"uppercut", &"crush"]
const CLIPBOARD: Array[StringName] = [&"behead", &"split", &"throat", &"uppercut"]
## Zo dichtbij moet een muur zijn om hem eraan vast te prikken.
const WALL_REACH := 1.1
const WOOD := Color("c9962e")
const BOARD := Color("5b4028")
const PAPER := Color("bdbbb0")

static var _last: Dictionary[StringName, StringName] = {}
static var _stump: Mesh
## Voor tests en demo's: deze variant, als hij kan. Geldt één keer.
static var forced: StringName = &""

var variant: StringName

var _victim: Person
var _look: CharacterLook
## Vlak, van de aanvaller naar het slachtoffer.
var _way: Vector3
var _size: float
var _is_down: bool = false
var _stuck: Mesh
var _is_blade: bool = false


## `tool` is de oorzaak van de Blow. `stuck` is wat er blijft zitten; zonder dat laat
## een mes alleen een wond na.
static func play(victim: Person, attacker: Node3D, tool: StringName, stuck: Mesh = null) -> Finisher:
	var finisher := Finisher.new()
	finisher.name = "Finisher"
	finisher._victim = victim
	finisher._look = victim.look
	finisher._stuck = stuck
	finisher._is_blade = tool in Weapon.BLADES
	var way := victim.global_position - attacker.global_position if attacker != null else -victim.global_basis.z
	way.y = 0.0
	finisher._way = way.normalized() if way.length() > 0.05 else victim.global_basis.z
	finisher._size = randf_range(0.75, 1.3)
	finisher._is_down = victim.look.is_limp
	victim.add_child(finisher)
	finisher.variant = finisher._choose(tool)
	finisher._run()
	return finisher


func _choose(tool: StringName) -> StringName:
	var kind: StringName = &"pencil" if tool in [&"pencil", &"thrown"] else &"blade" if _is_blade \
			else &"clipboard" if tool == &"clipboard" else &"blunt"
	var options: Array[StringName] = {&"pencil": PENCIL, &"blade": BLADE, &"clipboard": CLIPBOARD, &"blunt": BLUNT}[kind].duplicate()
	if _stuck != null:
		options.assign([&"eye", &"neck", &"chest", &"wall"]) # het moet ergens in blijven zitten
	if _is_down or _wall_behind().is_empty():
		options.erase(&"wall")
	if not _look._has_head:
		options = [&"chest"] if kind in [&"pencil", &"blade"] else [&"uppercut"]
	if options.size() > 1:
		options.erase(_last.get(kind, &""))
	var chosen: StringName = forced if forced in options else options.pick_random()
	forced = &""
	_last[kind] = chosen
	return chosen


func _run() -> void:
	if not _is_down:
		_look.hold_limp()
	await call("_do_" + variant)
	queue_free()


# --- Potlood ---

## In het oog. Blijft zitten.
func _do_eye() -> void:
	var eyes := AccessoryBuilder._eyes(_look.appearance)
	var side: float = [-1.0, 1.0].pick_random()
	var at := Vector3(side * eyes.size.x * 0.31, eyes.get_center().y, eyes.position.z)
	var along := Vector3(side * randf_range(0.0, 0.35), randf_range(-0.05, 0.35), -1).normalized()
	_look.stick("Head", _pencil(at, along))
	_look.flinch(_way, 1.6)
	_sound(&"squish")
	Gore.spray(_ground(), _bone("Head") + Vector3.UP * 0.08, -_way, 0.35 * _size)
	await _wait(randf_range(0.25, 0.5))
	_look.flinch(_side(), 0.8)
	await _wait(randf_range(0.1, 0.25))
	_let_fall(_way * randf_range(0.6, 2.2))


## In de hals, met een fontein die langzaam ophoudt.
func _do_neck() -> void:
	var side: float = [-1.0, 1.0].pick_random()
	var neck := _rest("Neck")
	var out := Vector3(side, randf_range(0.1, 0.5), randf_range(-0.7, 0.1)).normalized()
	_look.stick("Neck", _pencil(neck + out * 0.045 + Vector3.UP * 0.02, out))
	_look.flinch(_side() * side, 1.1)
	_sound(&"squish")
	_fountain("Neck", out, randi_range(6, 10))
	await _wait(randf_range(0.45, 0.8))
	_let_fall((_side() * side + _way * 0.5) * randf_range(0.7, 1.6))


## Door de borst in de muur. Daar hangt hij even, en glijdt dan omlaag.
func _do_wall() -> void:
	var wall := _wall_behind()
	var normal: Vector3 = wall["normal"]
	var goal: Vector3 = wall["position"] + normal * 0.2
	var from := _victim.global_position
	var back := Vector3(goal.x, from.y, goal.z)
	var turned := atan2(-normal.x, -normal.z)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	tween.tween_property(_victim, "global_position", back, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_victim, "rotation:y", _victim.rotation.y + angle_difference(_victim.rotation.y, turned), 0.14)
	_look.flinch(_way, 0.8)
	await _wait(0.15)
	_sound(&"impact")
	_sound(&"squish")
	_shake(0.15)
	_look.stick("Torso", _pencil(_rest("Chest") + Vector3(randf_range(-0.05, 0.05), 0.0, -0.1), Vector3(0, 0.1, -1)))
	Gore.spray(_ground(), _bone("Chest"), -normal, 0.6 * _size)
	Gore.spray(_ground(), _bone("Chest"), normal, 0.3 * _size)
	await _wait(randf_range(0.1, 0.3))
	_let_fall(Vector3.ZERO)
	if _look._ragdoll != null:
		_look._ragdoll.pin(Ragdoll.CHEST, _bone("Chest"), randf_range(1.0, 2.4))


## Recht in het hart, tussen de pennen. Eén rechte straal.
func _do_chest() -> void:
	_look.stick("Torso", _pencil(_rest("Chest") + Vector3(-0.05, -0.05, -0.1), Vector3(randf_range(-0.3, 0.3), 0.2, -1)))
	_look.flinch(_way, 1.3)
	_sound(&"squish")
	_fountain("Chest", Vector3(0, 0.4, -1), randi_range(2, 4))
	await _wait(randf_range(0.3, 0.7))
	_let_fall(_way * randf_range(0.8, 2.6))


# --- Klembord ---

## Het hoofd eraf. Het rolt weg, met bril en haar.
func _do_behead() -> void:
	_look.flinch(_side(), 1.4)
	await _wait(randf_range(0.02, 0.08))
	_sound(&"slam")
	_sound(&"squish")
	_shake(0.2)
	_look.behead(_way * randf_range(1.2, 3.2) + _side() * randf_range(-1.6, 1.6) + Vector3.UP * randf_range(1.6, 3.4))
	_fountain("Neck", Vector3.UP, randi_range(7, 11))
	# Even blijft hij staan. Hij had nog een vergadering.
	await _wait(randf_range(0.2, 0.7))
	_let_fall((_way * randf_range(-0.4, 1.4) + _side() * randf_range(-0.8, 0.8)))


## Het klembord blijft bovenin steken.
func _do_split() -> void:
	var board := _box(Vector3(0.012, 0.24, 0.33), BOARD)
	board.add_child(_box(Vector3(0.016, 0.2, 0.28), PAPER))
	var crown := _rest("Head_end")
	var eyes := AccessoryBuilder._eyes(_look.appearance)
	board.position = Vector3(randf_range(-0.03, 0.03), lerpf(eyes.end.y, crown.y, 0.5) + 0.1, crown.z - 0.04)
	board.rotation = Vector3(randf_range(-0.35, 0.15), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
	_look.stick("Head", board)
	_look.flinch(_way, 1.8)
	_sound(&"clang")
	_sound(&"squish")
	_shake(0.18)
	Gore.spray(_ground(), _bone("Head_end"), Vector3.UP + _side() * randf_range(-0.6, 0.6), 0.8 * _size)
	await _wait(randf_range(0.3, 0.75))
	_look.flinch(_side(), 0.7)
	await _wait(0.1)
	_let_fall(_way * randf_range(-0.8, 1.2))


## De rand van het klembord langs de keel: een waaier.
func _do_throat() -> void:
	var side: float = [-1.0, 1.0].pick_random()
	_look.flinch(_side() * side, 1.2)
	_sound(&"squish")
	var front := -_victim.global_basis.z.normalized()
	for i in 5:
		var turn := lerpf(-1.0, 1.0, i / 4.0) * side
		Gore.spray(_ground(), _bone("Neck"), front.rotated(Vector3.UP, turn) + Vector3.UP * 0.2, 0.2 * _size)
		await _wait(0.03)
	_fountain("Neck", Vector3(0, 0.3, -1), randi_range(3, 5))
	await _wait(randf_range(0.35, 0.65))
	_let_fall((front + _side() * randf_range(-0.6, 0.6)) * randf_range(0.6, 1.6))


## Van onderen tegen de kin: hij gaat van de vloer.
func _do_uppercut() -> void:
	_look.flinch(_way, 2.2)
	_sound(&"clang")
	_sound(&"impact")
	_shake(0.2)
	Gore.spray(_ground(), _bone("Head"), Vector3.UP + _way * 0.7, 0.7 * _size)
	await _wait(randf_range(0.05, 0.12))
	_let_fall(_way * randf_range(1.6, 3.0) + Vector3.UP * randf_range(2.2, 3.6))


## Iets hards tegen de slaap. Eén tel lijkt het mee te vallen.
func _do_crush() -> void:
	var side: float = [-1.0, 1.0].pick_random()
	_look.flinch(_side() * side + _way * 0.4, 2.0)
	_sound(&"impact")
	_shake(0.18)
	Gore.spray(_ground(), _bone("Head"), _side() * side + Vector3.UP * 0.4, 0.6 * _size)
	await _wait(randf_range(0.15, 0.6))
	_let_fall((_side() * side + _way * randf_range(0.0, 0.9)) * randf_range(1.0, 2.6))


# --- Hulpjes ---

func _let_fall(push: Vector3) -> void:
	if not is_instance_valid(_look) or not _look._is_held:
		return
	_look.settled.connect(_leave_pool.bind(_look), CONNECT_ONE_SHOT)
	_look.release_limp(push, _bone("Neck"))


## Waar hij blijft liggen, komt nog een plas bij.
static func _leave_pool(_place: Vector3, _angle: float, look: CharacterLook) -> void:
	var chest := look.bone_position("Neck")
	Gore.pool(Gore.ground_of(look), Vector3(chest.x, look.global_position.y, chest.z), randf_range(0.28, 0.5), 5, Gore.BLOOD, true)


## Stootjes bloed uit een bot. `out` staat in de assen van de rusthouding.
func _fountain(bone: String, out: Vector3, beats: int) -> void:
	var fountain := BloodFountain.new()
	fountain.look = _look
	fountain.bone = bone
	fountain.out = out
	fountain.beats = beats
	fountain.amount = 0.22 * _size
	_look.add_child(fountain)


## De muur waar hij naartoe geduwd wordt, of een lege Dictionary.
func _wall_behind() -> Dictionary:
	var from := _victim.global_position + Vector3.UP * 1.25
	var ray := PhysicsRayQueryParameters3D.create(from, from + _way * WALL_REACH, 1)
	var hit := _victim.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit["normal"].y) > 0.2 or _victim.is_seated:
		return {}
	return hit


func _wait(seconds: float) -> void:
	await get_tree().create_timer(0.0 if _is_down else seconds, false, true).timeout


func _bone(bone_name: String) -> Vector3:
	return _look.bone_position(bone_name)


## Plek van een bot in rusthouding, zoals AccessoryBuilder rekent.
func _rest(bone_name: String) -> Vector3:
	var skeleton := CharacterParts.skeleton_of(_look.appearance.model)
	return CharacterParts.placement(_look.appearance.model) * skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin


func _side() -> Vector3:
	return _way.cross(Vector3.UP)


func _ground() -> Node:
	return Gore.ground_of(_victim)


func _sound(id: StringName) -> void:
	Sfx.play(_victim, id, _bone("Neck"), randf_range(-5.0, 0.0), randf_range(0.85, 1.2))


func _shake(amount: float) -> void:
	get_tree().call_group("camera_rig", "shake", amount)


## Een potlood dat er voor een derde in zit; `out` wijst van het lichaam af.
func _pencil(at: Vector3, out: Vector3) -> Node3D:
	var result := Node3D.new()
	result.position = at
	result.basis = Basis(Quaternion(Vector3.UP, out))
	if _stuck != null:
		var blade := MeshInstance3D.new()
		blade.mesh = _stuck
		var box := _stuck.get_aabb()
		blade.rotation.x = -PI / 2.0 # de punt wijst naar binnen
		blade.position = Vector3(0, box.size.z * 0.5 - 0.09 - box.get_center().z, box.get_center().y)
		result.add_child(blade)
		return result
	if _is_blade:
		var wound := _box(Vector3(0.035, 0.012, 0.012), Gore.BLOOD)
		result.add_child(wound)
		return result
	var shaft := _box(Vector3(0.016, 0.17, 0.016), WOOD)
	shaft.position.y = 0.05
	result.add_child(shaft)
	var rubber := _box(Vector3(0.018, 0.02, 0.018), Color("c98a86"))
	rubber.position.y = 0.143
	result.add_child(rubber)
	return result


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = CharacterParts.material(color)
	node.mesh = box
	return node


## Het vlak waar een hoofd gezeten heeft.
static func stump_mesh() -> Mesh:
	if _stump == null:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.05
		mesh.bottom_radius = 0.056
		mesh.height = 0.03
		mesh.radial_segments = 10
		mesh.rings = 1
		mesh.material = Gore.material_of(Gore.BLOOD)
		_stump = mesh
	return _stump
