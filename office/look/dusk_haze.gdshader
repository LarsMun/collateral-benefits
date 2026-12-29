shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Dusk glow beyond the railing: bright at floor level, fading upwards,
// downwards and to the sides. There is nothing else to see.

uniform vec3 glow_color : source_color = vec3(0.62, 0.3, 0.12);
uniform float strength = 0.8;
/// Where in the plane the glow is strongest, 0 is the top.
uniform float middle = 0.4;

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
	float sides = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	float height = smoothstep(0.0, middle, UV.y) * smoothstep(1.0, middle, UV.y);
	float drift = 0.7 + 0.5 * noise(vec2(UV.x * 5.0 + TIME * 0.03, UV.y * 3.0));
	ALBEDO = glow_color * strength * sides * height * height * drift;
}
