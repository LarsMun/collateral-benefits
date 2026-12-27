shader_type spatial;
render_mode unshaded;
// Het bedrijf kijkt vriendelijk mee. Abstract teken: een open ring met een
// stip en een glimlach. De tekst ernaast is een Label3D.

uniform vec3 back_color : source_color = vec3(0.02, 0.10, 0.11);
uniform vec3 sign_color : source_color = vec3(0.55, 0.95, 0.86);
uniform float energy = 1.5;
/// Breedte gedeeld door hoogte.
uniform float aspect = 2.1;
/// Midden van het teken, 0 is het midden van het scherm.
uniform float sign_x = -0.62;

float arc(vec2 p, float radius, float middle, float opening) {
	float angle = atan(p.y, p.x) - middle;
	angle = abs(mod(angle + PI, TAU) - PI);
	float d = abs(length(p) - radius);
	vec2 tip = vec2(cos(middle + opening), sin(middle + opening)) * radius;
	vec2 other = vec2(cos(middle - opening), sin(middle - opening)) * radius;
	return angle < opening ? d : min(length(p - tip), length(p - other));
}

float soft(float d, float width) {
	float w = fwidth(d) + 0.002;
	return 1.0 - smoothstep(width - w, width + w, d);
}

void fragment() {
	vec2 p = vec2((UV.x * 2.0 - 1.0) * aspect, 1.0 - UV.y * 2.0);
	vec2 q = p - vec2(sign_x * aspect, 0.03);
	float breathe = 0.5 + 0.5 * sin(TIME * 1.1);
	float ring = arc(q, 0.62 + 0.012 * breathe, radians(228.0), radians(158.0));
	float smile = arc(q - vec2(0.0, 0.08), 0.36, radians(270.0), radians(52.0));
	float blink = 1.0 - smoothstep(0.985, 0.995, sin(TIME * 0.9)) * 0.85;
	float eye = length((q - vec2(0.0, 0.16)) * vec2(1.0, 1.0 / blink));
	float sign = max(max(soft(ring, 0.055), soft(smile, 0.05)), soft(eye, 0.095));
	float halo = exp(-max(length(q) - 0.45, 0.0) * 2.6) * (0.25 + 0.1 * breathe);
	vec3 color = back_color * (0.8 + 0.35 * UV.y);
	color += sign_color * halo * 0.45;
	color = mix(color, sign_color * energy, sign);
	color *= 0.94 + 0.06 * sin((UV.y * 60.0 - TIME * 1.5) * TAU / 2.0);
	vec2 edge = smoothstep(vec2(0.5), vec2(0.46, 0.44), abs(UV - 0.5));
	ALBEDO = color * mix(0.6, 1.0, edge.x * edge.y);
}
