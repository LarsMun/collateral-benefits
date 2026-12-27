shader_type spatial;
render_mode unshaded;
// Knipperende lampjes. Elk lampje heeft één vaste UV: x kiest de kleur, y het ritme.

uniform vec3 color_a : source_color = vec3(0.25, 0.95, 0.75);
uniform vec3 color_b : source_color = vec3(0.35, 0.7, 1.0);
uniform vec3 color_c : source_color = vec3(1.0, 0.62, 0.15);
uniform float energy = 1.6;

void fragment() {
	vec3 color = UV.x < 0.62 ? color_a : (UV.x < 0.9 ? color_b : color_c);
	float beat = sin(TIME * (1.5 + 7.0 * fract(UV.y * 13.7)) + UV.y * 60.0);
	float on = UV.x < 0.3 ? 1.0 : step(-0.2, beat);
	ALBEDO = color * energy * mix(0.12, 1.0, on);
}
