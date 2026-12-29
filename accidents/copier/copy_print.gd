class_name CopyPrint
extends SubViewport
## Makes a print of someone pressed against the glass plate: on the left from
## the front, on the right from the back. Each half is WIDTH by HEIGHT metres.

const LOOK := preload("res://people/look/character_look.tscn")
const WIDTH := 1.1
const HEIGHT := 2.2

var _appearance: Appearance


static func of(appearance: Appearance) -> CopyPrint:
	var result := CopyPrint.new()
	result._appearance = appearance
	return result


func _ready() -> void:
	size = Vector2i(640, 640)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for side: float in [1.0, -1.0]:
		var look: CharacterLook = LOOK.instantiate()
		add_child(look)
		look.apply(_appearance)
		look.position.x = WIDTH / 2.0 * side
		look.rotation.y = 0.0 if side > 0.0 else PI
		look.scale = Vector3(1.12, 1.0, 1.0) # squashed, so a bit wider
		CopierClips.play(look, CopierClips.PRESSED, 0.0)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = HEIGHT
	camera.position = Vector3(0.0, HEIGHT / 2.0 - 0.06, -4.0)
	camera.rotation.y = PI
	camera.far = 10.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.7
	add_child(camera)
	# Hard light straight from the front, as with a copy.
	var lamp := DirectionalLight3D.new()
	lamp.rotation = Vector3(deg_to_rad(-12), PI - 0.25, 0)
	lamp.light_energy = 0.75
	add_child(lamp)


## The print is done; it stays as it is.
func freeze() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
