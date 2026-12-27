// Alles buiten het raam valt weg in het donker van RoomView, en hangt achter het
// gloedvlak. Daarom houdt een punt buiten zijn plek op het scherm en zijn licht,
// maar schuift zijn diepte in de smalle strook tussen muur en gloed.
// Werkt voor een orthografische camera.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.9;
/// Vlak van het raam: normaal naar binnen, en de afstand tot de oorsprong.
uniform vec4 pane;

/// Bovenrand van de muur. Daarboven zou je losse stukjes over de muur zien zweven.
uniform float top = 1000.0;

varying float seen_height;

const float START = -0.055; // achterkant van het kozijn
const float STRIP = 0.13; // de gloed hangt op -0.2

vec4 squeezed(vec3 world, vec3 to_camera) {
	float inside = dot(world, pane.xyz) - pane.w;
	float slope = dot(to_camera, pane.xyz);
	if (inside < START && slope > 0.1) {
		float beyond = START - inside;
		float squeezed_inside = START - STRIP * beyond / (beyond + 1.0);
		world += to_camera * (squeezed_inside - inside) / slope;
	}
	return vec4(world, 1.0);
}

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (!IN_SHADOW_PASS) {
		world = squeezed(world.xyz, INV_VIEW_MATRIX[2].xyz);
	}
	seen_height = dot(world.xyz, pane.xyz) - pane.w < START ? world.y : -1000.0;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * world);
}
