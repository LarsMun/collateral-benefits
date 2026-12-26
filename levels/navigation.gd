extends NavigationRegion3D
## Berekent waar vijanden kunnen lopen. Muren en vloeren staan in de groep
## "nav_static" en worden één keer ingelezen; alles wat kapot kan staat in
## "nav_dynamic" en wordt opnieuw ingelezen zodra er een object verdwijnt.

@export var props: Node

var _static_geometry: NavigationMeshSourceGeometryData3D
var _dirty: bool = false
var _baking: bool = false


func _ready() -> void:
	# Werk op een kopie, zodat de instellingen in de scène onaangetast blijven.
	navigation_mesh = navigation_mesh.duplicate()
	props.child_exiting_tree.connect(func(_node: Node) -> void: _dirty = true)
	# Wacht tot de CSG-blokken hun vorm hebben opgebouwd.
	await get_tree().physics_frame
	_static_geometry = _parse(&"nav_static")
	_dirty = true


func _process(_delta: float) -> void:
	if _dirty and not _baking and _static_geometry:
		_dirty = false
		_bake()


func _parse(group: StringName) -> NavigationMeshSourceGeometryData3D:
	var data := NavigationMeshSourceGeometryData3D.new()
	navigation_mesh.geometry_source_group_name = group
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, data, self)
	return data


func _bake() -> void:
	_baking = true
	var data := _parse(&"nav_dynamic")
	data.merge(_static_geometry)
	var result: NavigationMesh = navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data_async(
			result, data, _on_baked.bind(result))


func _on_baked(result: NavigationMesh) -> void:
	navigation_mesh = result
	_baking = false
