shader_type spatial;
render_mode cull_disabled;
// Het origineel, zo plat als papier. Komt uit een gleuf, buigt omlaag en ligt
// met het laatste stuk op de vloer. Handen eerst, dus de bovenkant gaat voorop.

uniform sampler2D print_texture : source_color, filter_linear;
uniform float len = 2.2;
// Hoogte van de gleuf boven de vloer.
uniform float drop = 1.25;
// Zoveel meter steekt eruit.
uniform float advance = 0.0;
uniform float wobble = 0.0;

const float BEND = 0.17;

// Plek op de baan, s meter na de gleuf: x is naar buiten, y omhoog.
vec2 path(float s) {
	float quarter = BEND * PI * 0.5;
	s = max(s, -0.08) - 0.03;
	if (s < 0.0) return vec2(s, 0.0);
	if (s < quarter) return vec2(sin(s / BEND), cos(s / BEND) - 1.0) * BEND;
	s -= quarter;
	float straight = drop - 2.0 * BEND - 0.03;
	if (s < straight) return vec2(BEND, -BEND - s);
	s -= straight;
	if (s < quarter) return vec2(BEND * (2.0 - cos(s / BEND)), -BEND - straight - sin(s / BEND) * BEND);
	return vec2(2.0 * BEND + s - quarter, -drop + 0.03);
}

void vertex() {
	float s = advance - UV.y * len;
	vec2 at = path(s);
	vec2 along = normalize(path(s + 0.01) - path(s - 0.01) + vec2(1e-5, 0.0));
	float sway = wobble * sin(TIME * 7.0 + s * 3.0) * smoothstep(0.1, 1.0, s) * 0.05;
	VERTEX = vec3(-at.x - sway, at.y, VERTEX.x);
	NORMAL = -vec3(along.y, along.x, 0.0);
}

void fragment() {
	vec4 print = texture(print_texture, vec2(UV.x * 0.5 + (FRONT_FACING ? 0.5 : 0.0), UV.y));
	ALBEDO = min(print.rgb * 1.3, vec3(1.0));
	EMISSION = print.rgb * 0.1;
	ALPHA = print.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.75;
}
