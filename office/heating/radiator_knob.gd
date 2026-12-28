class_name RadiatorKnob
extends Sabotage
## Draaiknop van een radiator. Open wordt de radiator heet, en wie in die kolom
## het dichtst bij het raam zit krijgt het warm. Zakt vanzelf terug. Aan een
## radiator draaien mag iedereen zien.

## Van het midden van de radiator tot de knop.
const PLACE := Vector3(0.79, 0.13, 0.03)
## Zo lang blijft hij hoogstens open.
const OPEN_TIME := 50.0
## Pas na zo lang is de warmte bij het bureau.
const HEAT_UP := Vector2(2.0, 4.5)
const CHECK_INTERVAL := 0.3
const SEAT_DISTANCE := 0.6
const TURN := 2.2
const HOT := Color(0.95, 0.5, 0.16)

var heating: Heating
var radiator: Node3D
## 1 is rechts van de radiator, -1 links.
var side: float = 1.0
var desks: Array[Workstation] = []
## Wie het nu door deze radiator warm heeft, of null.
var guest: FreshAir

var _open_left: float = 0.0
var _delay: float = 0.0
## 0 is koud, 1 is heet.
var _heat: float = 0.0
var _dial: Node3D
var _air: CPUParticles3D
var _metal: Array[StandardMaterial3D] = []
var _cold: Array[Color] = []


func _ready() -> void:
	super()
	label = "ACTION_RADIATOR"
	work_time = 0.8
	global_transform = radiator.global_transform * Transform3D(Basis.IDENTITY, PLACE * Vector3(side, 1, 1))
	_build()


func is_open() -> bool:
	return _open_left > 0.0


func is_innocent() -> bool:
	return true


func can_perform() -> bool:
	return not is_open() and heating.has_window()


func perform(_actor: Node3D) -> bool:
	if not can_perform():
		return false
	heating.favour(self)
	_open_left = OPEN_TIME
	_delay = randf_range(HEAT_UP.x, HEAT_UP.y)
	Sfx.play(self, &"rattle", global_position, -14.0, 0.8)
	# Niet via Events: wie dat ziet, wordt getuige, en dit is geen overtreding.
	performed.emit()
	get_tree().call_group("office_hud", "announce", Texts.pick("RADIATOR_ON"))
	return true


## De knop zakt terug. Wie er nog zat te puffen, knapt op.
func cool() -> void:
	_open_left = 0.0
	if is_instance_valid(guest) and guest.is_at_desk():
		guest.finish()
	guest = null


func _physics_process(delta: float) -> void:
	_show(delta)
	if not is_open():
		return
	_open_left -= delta
	if not is_open() or not heating.has_window():
		cool()
		return
	if is_instance_valid(guest) and not guest.is_finished():
		if not guest.is_at_desk():
			cool() # hij is onderweg, meer is niet nodig
		return
	_delay -= delta
	if _delay > 0.0:
		return
	_delay = CHECK_INTERVAL
	var person := _sitter()
	if person != null:
		guest = FreshAir.start(heating, person)


## Wie er zit, het dichtst bij de radiator eerst.
func _sitter() -> Person:
	for desk in desks:
		if not is_instance_valid(desk):
			continue
		var seat := desk.to_global(Vector3(0.0, 0.0, 0.74))
		for person: Person in get_tree().get_nodes_in_group("staff"):
			if person.is_seated and Reach.flat_distance(person.global_position, seat) < SEAT_DISTANCE \
					and FreshAir.can_start(person):
				return person
	return null


# --- Uiterlijk ---

func _build() -> void:
	# De radiator deelt zijn materiaal met de andere, dus eerst een eigen kopie.
	for part: MeshInstance3D in radiator.find_children("*", "MeshInstance3D", true, false):
		var copy: StandardMaterial3D = part.get_active_material(0).duplicate()
		copy.emission_enabled = true
		copy.emission = HOT
		copy.emission_energy_multiplier = 0.0
		part.set_surface_override_material(0, copy)
		_metal.append(copy)
		_cold.append(copy.albedo_color)

	var pipe := FurnitureBuilder.new()
	pipe.tube("chrome", FurnitureBuilder.smooth([Vector3(-0.1 * side, -0.02, -0.03), Vector3(0, -0.02, -0.03),
			Vector3(0, -0.12, -0.03), Vector3(0, -0.5, -0.03)], 4), 0.014, 8)
	_add(pipe, self)

	_dial = Node3D.new()
	# Schuin omhoog, zodat je de stand kunt zien.
	_dial.basis = Basis(Vector3.RIGHT, deg_to_rad(50.0))
	add_child(_dial)
	var dial := FurnitureBuilder.new()
	dial.cylinder("chrome", 0.036, 0.035, Vector3(0, -0.02, 0), 0.004, 14)
	dial.cylinder("plastic_beige", 0.072, 0.075, Vector3(0, 0.015, 0), 0.01, 18)
	dial.box("accent_mustard", Vector3(0.02, 0.012, 0.062), Vector3(0, 0.092, -0.036), 0.003)
	_add(dial, _dial)

	_air = SmokePuffs.make(16, 0.36, 2.4)
	_air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_air.emission_box_extents = Vector3(0.6, 0.02, 0.02)
	_air.color_ramp.colors = PackedColorArray([Color(1.0, 0.72, 0.42, 0.0),
			Color(1.0, 0.74, 0.46, 0.2), Color(1.0, 0.85, 0.68, 0.0)])
	_air.preprocess = 0.0
	_air.emitting = false
	add_child(_air)
	_air.global_position = radiator.global_position + radiator.global_basis * Vector3(0.0, 0.5, 0.26)


func _add(builder: FurnitureBuilder, parent: Node3D) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = builder.build()
	parent.add_child(visual)


func _show(delta: float) -> void:
	_air.emitting = is_open()
	var goal := 1.0 if is_open() else 0.0
	if _heat == goal:
		return
	_heat = move_toward(_heat, goal, delta * (0.5 if is_open() else 0.12))
	# De knop zelf is sneller dan het ijzer.
	var turned := minf(_heat * 3.0, 1.0) if is_open() else _heat
	_dial.basis = Basis(Vector3.RIGHT, deg_to_rad(50.0)) * Basis(Vector3.UP, -TURN * turned)
	for i in _metal.size():
		_metal[i].albedo_color = _cold[i].lerp(HOT, 0.55 * _heat)
		_metal[i].emission_energy_multiplier = 0.35 * _heat
