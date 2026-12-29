shader_type spatial;
// Office wall: faded paint above, panelling below, dirt along the edges.
// Height counts from the floor (y = 0).

uniform vec3 paint_color : source_color = vec3(0.68, 0.66, 0.57);
uniform vec3 panel_color : source_color = vec3(0.225, 0.295, 0.285);
uniform float panel_height = 0.82;
uniform float panel_width = 0.5;
uniform float wall_height = 3.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.55;

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float across = abs(world_normal.x) > 0.5 ? world_position.z : world_position.x;
	float y = world_position.y;
	float panel = 1.0 - step(panel_height, y);
	float groove = smoothstep(0.468, 0.49, abs(fract(across / panel_width) - 0.5));
	vec3 lower = panel_color * (1.0 - 0.45 * groove) * (0.93 + 0.12 * hash(vec2(floor(across / panel_width), 3.0)));
	vec3 color = mix(paint_color, lower, panel);

	float smudge = noise(vec2(across, y) * 1.3) * 0.6 + noise(vec2(across, y) * 4.7) * 0.4;
	float streaks = noise(vec2(across * 7.0, y * 0.5));
	float top = smoothstep(wall_height * 0.7, wall_height, y) * (0.45 + 0.55 * streaks);
	float bottom = 1.0 - smoothstep(0.0, 0.45, y);
	color *= 1.0 - dirt * (0.25 * smoothstep(0.45, 0.85, smudge) + 0.45 * top + 0.4 * bottom);
	ALBEDO = color;
	ROUGHNESS = mix(0.92, 0.6, panel);
	SPECULAR = 0.3;
}
