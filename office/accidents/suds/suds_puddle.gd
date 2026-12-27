class_name SudsPuddle
extends Spill
## Grote gladde plas zeepsop. Glijdt iemand uit, dan zorgt SlipShow voor de rest.
## Los te gebruiken: zet suds_puddle.tscn op de vloer, of roep pour() aan.

## Voor de melding van de AI, hooguit één per plas. Vul {naam} in met format.
const REPORTS: Array[String] = [
	"De vloer is nat. Dat was de bedoeling van de vloer niet.",
	"{naam} heeft de vloer getest. De vloer is geslaagd.",
	"{naam} is tijdelijk horizontaal inzetbaar.",
	"Wij zien {naam} vandaag grote stappen maken.",
	"{naam} houdt zich niet aan de looproute, maar is wel eerder op de bestemming.",
	"De vloer is schoner dan het beleid voorschrijft. Dank aan het schoonmaakteam.",
	"Valincident met {naam}. Geen verzuim, dus geen incident.",
]
const SCENE := "res://office/accidents/suds/suds_puddle.tscn"
## Zoveel langzamer loopt de speler erdoorheen.
const CAREFUL := 0.55
const BUBBLES := 34

var _announced: bool = false
var _careful_player: Consultant
var _player_speed: float
## Per bel: plek (x, z), maat, en wanneer hij knapt.
var _bubbles: Array[Vector4] = []

@onready var _domes: MultiMeshInstance3D = $Domes
@onready var _floating: CPUParticles3D = $Floating


## Giet een plas uit op `from`, die in `direction` wegloopt. Hij blijft aan deze
## kant van een muur.
static func pour(parent: Node, from: Vector3, direction: Vector3) -> SudsPuddle:
	var puddle: SudsPuddle = load(SCENE).instantiate()
	parent.add_child(puddle)
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var away := puddle.radius * 0.95
	var start := from + Vector3.UP * 0.25
	var ray := PhysicsRayQueryParameters3D.create(start, start + flat * (away + 0.35), WALL_LAYER)
	var hit := puddle.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		away = maxf(start.distance_to(hit.position) - 0.35, 0.0)
	puddle.global_transform = Transform3D(Basis.IDENTITY, from + flat * away)
	puddle.reset_physics_interpolation()
	puddle.source = -flat * away
	puddle._resize()
	return puddle


func _ready() -> void:
	super()
	person_slipped.connect(_on_person_slipped)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _domes.multimesh.mesh
	multi.instance_count = BUBBLES
	_domes.multimesh = multi
	for i in BUBBLES:
		_bubbles.append(_new_bubble())


func _exit_tree() -> void:
	_let_player_go()


func _physics_process(delta: float) -> void:
	super(delta)
	var player: Consultant = null
	for body in get_overlapping_bodies():
		if body is Consultant:
			player = body
	if player != _careful_player:
		_let_player_go()
		if player != null:
			_careful_player = player
			_player_speed = player.speed
			player.speed = _player_speed * CAREFUL


func _process(_delta: float) -> void:
	var middle := to_local(center())
	for i in BUBBLES:
		var bubble := _bubbles[i]
		if age > bubble.w:
			bubble = _new_bubble()
			_bubbles[i] = bubble
		var place := Vector2(bubble.x, bubble.y)
		var is_wet := place.distance_to(Vector2(middle.x, middle.z)) < current_radius() * 0.8
		var grown := smoothstep(0.0, 0.25, bubble.w - age) if is_wet else 0.0
		grown *= smoothstep(1.0, 0.4, dryness)
		_domes.multimesh.set_instance_transform(i, Transform3D(
				Basis.from_scale(Vector3.ONE * maxf(bubble.z * grown, 0.0001)), Vector3(place.x, 0.0, place.y)))
	_floating.emitting = dryness < 0.4


func _new_bubble() -> Vector4:
	var place := Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * radius * 0.85
	# Niet door een muur heen.
	if is_inside_tree() and age > 0.0 and not _wall_before(to_global(Vector3(place.x, 0.0, place.y))).is_empty():
		place = Vector2.ZERO
	return Vector4(place.x, place.y, 0.035 + 0.1 * pow(randf(), 2.0), age + randf_range(1.5, 7.0))


func _let_player_go() -> void:
	if is_instance_valid(_careful_player):
		_careful_player.speed = _player_speed
	_careful_player = null


func _on_person_slipped(person: Person) -> void:
	SlipShow.start(person, center())
	if _announced:
		return
	_announced = true
	var text: String = REPORTS.pick_random()
	get_tree().call_group("office_hud", "announce", text.format({"naam": person.display_name}))
	# De speler wil dit zien, maar alleen als hij erbij is.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.global_position.distance_to(person.global_position) < 12.0 \
			and OfficeRoom.at(get_tree(), player.global_position) == OfficeRoom.at(get_tree(), person.global_position):
		get_tree().call_group("camera_rig", "watch", person.global_position, 1.2)
