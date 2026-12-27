shader_type spatial;
// Vloer of wand met tegels, op basis van de wereldpositie. Vuil via ruis.

uniform vec3 tile_color : source_color = vec3(0.42, 0.46, 0.42);
uniform vec3 alt_color : source_color = vec3(0.3, 0.35, 0.32);
uniform vec3 grout_color : source_color = vec3(0.07, 0.07, 0.06);
uniform float tile_size = 0.6;
uniform float grout = 0.03;
uniform float dirt : hint_range(0.0, 1.0) = 0.5;
uniform float roughness : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
	vec3 n = abs(world_normal);
	vec2 uv = n.y > 0.5 ? world_position.xz : (n.x > 0.5 ? world_position.zy : world_position.xy);
	vec2 cell = floor(uv / tile_size);
	vec2 local = fract(uv / tile_size);
	float line = step(grout / tile_size, min(min(local.x, local.y), min(1.0 - local.x, 1.0 - local.y)));
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 color = mix(tile_color, alt_color, checker) * (0.88 + 0.12 * hash(cell));
	float smudge = noise(uv * 0.9) * 0.6 + noise(uv * 3.1) * 0.4;
	color *= mix(1.0, smoothstep(0.1, 0.75, smudge) * 0.75 + 0.25, dirt);
	ALBEDO = mix(grout_color, color, line);
	ROUGHNESS = mix(0.95, roughness, line);
}
