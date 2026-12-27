class_name Spill
extends Reactive
## Plas op de vloer. Nat is altijd waar; met SLIPPERY glijd je erop uit, en als
## hij onder stroom komt te staan, is iedereen erin geweest.

const CAUSE := &"electrocution"
const PEOPLE_LAYERS := 10 # speler en personeel

@export var radius: float = 1.0
@export var color: Color = Color(0.45, 0.6, 0.7, 0.55)

var _material := StandardMaterial3D.new()


func _ready() -> void:
	collision_mask = PEOPLE_LAYERS
	if not traits.has(Traits.Type.WET):
		traits.append(Traits.Type.WET)
	_build()
	super()
	body_entered.connect(_affect)
	traits_changed.connect(_on_traits_changed)


func _build() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 0.4
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.2
	add_child(collision)

	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.01
	_material.albedo_color = color
	_material.roughness = 0.05
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = _material
	var visual := MeshInstance3D.new()
	visual.mesh = disc
	visual.position.y = 0.015
	add_child(visual)


func _on_traits_changed() -> void:
	var live := has_trait(Traits.Type.POWERED)
	_material.emission_enabled = live
	_material.emission = Color(0.4, 0.75, 1.0)
	for body in get_overlapping_bodies():
		_affect(body)


func _affect(body: Node3D) -> void:
	var health := Health.of(body)
	if health == null or health.is_dead:
		return
	if has_trait(Traits.Type.POWERED):
		health.take_damage(INF, CAUSE)
	elif has_trait(Traits.Type.SLIPPERY) and body is Person:
		body.slip()
