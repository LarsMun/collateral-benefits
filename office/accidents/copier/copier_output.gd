class_name CopierOutput
extends Node3D
## Wat er uit de sorteerder komt: twintig kopieën, een nietje, en als laatste het
## origineel, dat blijft hangen. Maten gezien vanaf het Copier-meubel.

const COPIES := 20
## De eerste paar waaien alle kanten op, de rest vormt een stapel.
const STRAYS := 7
const SHEET_SIZE := Vector2(0.44, 0.62)
const SHEET_THICKNESS := 0.012
## Hier ligt wat er van hem over is.
const STACK := Vector3(-1.05, 0.0, 1.12)
const SLOT := Vector3(-1.285, 1.25, 0.0)
## Zover hangt het origineel eruit: tot aan de heupen.
const HANG := 1.5
## Bovenkant van de afdruk wijst van de camera af.
const UPRIGHT := -PI / 4.0
const STRAY_SPOTS: Array[Vector2] = [Vector2(-0.35, 1.65), Vector2(-1.85, 1.0), Vector2(-1.75, 1.85),
	Vector2(-0.95, 2.15), Vector2(0.35, 1.25), Vector2(-2.4, 1.45), Vector2(-0.1, 2.25)]

const SHEET_SOUND := preload("res://office/accidents/copier/sheet.wav")
const STAPLE_SOUND := preload("res://office/accidents/copier/staple.wav")
const JAM_SOUND := preload("res://office/accidents/copier/jam.wav")

var copies_out: int = 0

var _machine: CopierMachine
var _sheet_material := ShaderMaterial.new()
var _flat_material := ShaderMaterial.new()
var _stack := Node3D.new()
var _sheet_mesh := PlaneMesh.new()


# Niet pas in setup: dat gebeurt alleen als er echt iemand gekopieerd wordt.
func _ready() -> void:
	_stack.position = STACK
	add_child(_stack)


func setup(machine: CopierMachine, portrait: CopyPrint) -> void:
	_machine = machine
	_sheet_material.shader = preload("res://office/accidents/copier/copy_sheet.gdshader")
	_flat_material.shader = preload("res://office/accidents/copier/flat_person.gdshader")
	for material: ShaderMaterial in [_sheet_material, _flat_material]:
		material.set_shader_parameter("print_texture", portrait.get_texture())
	_flat_material.set_shader_parameter("drop", SLOT.y)
	_flat_material.set_shader_parameter("len", CopyPrint.HEIGHT)
	_sheet_mesh.size = SHEET_SIZE
	_sheet_mesh.material = _sheet_material


func eject_copy() -> void:
	var index := copies_out
	copies_out += 1
	var sheet := MeshInstance3D.new()
	sheet.mesh = _sheet_mesh
	add_child(sheet)
	var bin := index % 8
	var from := Vector3(-1.06, 0.38 + bin * 0.13, 0.62)
	var place := _landing(index)
	var spin := Vector3(randf_range(-2.5, 2.5), randf_range(-3, 3), randf_range(-2, 2))
	var control := from + Vector3(0, 0.45, 0.75)
	var fly := func(weight: float) -> void:
		var at := from.lerp(control, weight).lerp(control.lerp(place.origin, weight), weight)
		sheet.transform = Transform3D(place.basis * Basis.from_euler(spin * (1.0 - weight)), at)
	fly.call(0.0)
	sheet.reset_physics_interpolation()
	var tween := sheet.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(fly, 0.0, 1.0, 0.5 if index >= STRAYS else 0.8)
	if index >= STRAYS:
		tween.tween_callback(func() -> void: sheet.reparent(_stack))
	_machine.play(SHEET_SOUND, from, -3.0, 0.85 + 0.02 * index)
	_machine.shudder = 0.012


## Kedoenk: de stapel schrikt recht.
func staple() -> void:
	_machine.play(STAPLE_SOUND, STACK, 3.0)
	_machine.shudder = 0.02
	var pin := MeshInstance3D.new()
	pin.mesh = BoxMesh.new()
	pin.mesh.size = Vector3(0.11, 0.012, 0.018)
	pin.mesh.material = preload("res://office/furniture/materials/chrome.tres")
	var top := _landing(COPIES - 1)
	pin.position = top.origin - STACK + Basis(Vector3.UP, UPRIGHT) * Vector3(-0.14, 0.012, -0.25)
	pin.rotation.y = UPRIGHT + 0.7
	_stack.add_child(pin)
	pin.reset_physics_interpolation()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(_stack, "scale", Vector3(1.08, 0.35, 1.08), 0.05)
	tween.tween_property(_stack, "scale", Vector3(0.97, 1.25, 0.97), 0.08)
	tween.tween_property(_stack, "scale", Vector3.ONE, 0.1)


## Het origineel komt als laatste, handen eerst, en loopt vast.
func jam_original() -> void:
	var flat := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(CopyPrint.WIDTH, CopyPrint.HEIGHT)
	mesh.subdivide_depth = 70
	mesh.material = _flat_material
	flat.mesh = mesh
	flat.position = SLOT
	flat.custom_aabb = AABB(Vector3(-2.0, -1.4, -0.7), Vector3(2.2, 1.6, 1.4))
	flat.name = "Original"
	add_child(flat)
	_set_advance(0.0)
	_set_wobble(1.0)
	_machine.play(JAM_SOUND, SLOT, 2.0)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var stops: Array[float] = [0.55, 1.05, HANG]
	var from := 0.0
	for stop in stops:
		tween.tween_method(_set_advance, from, stop, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: _machine.shudder = 0.016)
		tween.tween_interval(0.13)
		from = stop
	tween.tween_method(_set_wobble, 1.0, 0.0, 1.6)


func _set_advance(value: float) -> void:
	_flat_material.set_shader_parameter("advance", value)


func _set_wobble(value: float) -> void:
	_flat_material.set_shader_parameter("wobble", value)


func _landing(index: int) -> Transform3D:
	# Dubbelzijdig: soms ligt de achterkant boven.
	var side := PI if index % 4 == 1 and index < COPIES - 1 else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 77 + 5
	if index < STRAYS:
		var spot := STRAY_SPOTS[index]
		return Transform3D(Basis.from_euler(Vector3(0, UPRIGHT + rng.randf_range(-0.6, 0.6), side)),
				Vector3(spot.x, 0.035 + 0.003 * index, spot.y))
	var height := 0.014 + (index - STRAYS) * SHEET_THICKNESS
	var turn := rng.randf_range(-0.16, 0.16) if index < COPIES - 1 else 0.0
	return Transform3D(Basis.from_euler(Vector3(0, UPRIGHT + turn, side)),
			STACK + Vector3(rng.randf_range(-0.03, 0.03), height, rng.randf_range(-0.03, 0.03)))
