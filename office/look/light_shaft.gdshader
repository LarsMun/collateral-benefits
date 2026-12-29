shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Visible beam of dirty light: bright at the window, gone before it reaches the floor.

uniform vec3 light_color : source_color = vec3(1.0, 0.72, 0.42);
uniform float strength = 0.07;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float sides = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float along = (1.0 - UV.y) * smoothstep(0.0, 0.04, UV.y);
	float dust = 0.65 + 0.35 * noise(vec2(UV.x * 5.0 + TIME * 0.05, UV.y * 2.0 - TIME * 0.04));
	ALBEDO = light_color * strength * sides * along * dust;
}
