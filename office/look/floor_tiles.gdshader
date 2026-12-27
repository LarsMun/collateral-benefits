shader_type spatial;
// Harde vloeren: zeil, tegels, verhoogde computervloer, beton. In meters, vanaf
// het midden van de vloer.

uniform vec3 color_a : source_color = vec3(0.4, 0.4, 0.36);
uniform vec3 color_b : source_color = vec3(0.3, 0.32, 0.3);
uniform vec3 grout_color : source_color = vec3(0.12, 0.13, 0.13);
uniform float tile_size = 0.5;
uniform float grout = 0.012;
uniform float gloss : hint_range(0.0, 1.0) = 0.5;
uniform float dirt : hint_range(0.0, 1.0) = 0.5;
/// Aandeel tegels met ventilatiegaatjes.
uniform float vents : hint_range(0.0, 1.0) = 0.0;
/// Slijtage rond deze lijnen: van (x, z) naar (x, z).
uniform vec4 paths[4];
uniform vec3 worn_color : source_color = vec3(0.5, 0.48, 0.42);

varying vec3 local;
varying vec3 local_normal;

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

float segment(vec2 p, vec4 line) {
	vec2 along = line.zw - line.xy;
	float h = clamp(dot(p - line.xy, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
	return length(p - line.xy - along * h);
}

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec2 p = local.xz;
	vec2 cell = floor(p / tile_size);
	vec2 inside = (fract(p / tile_size) - 0.5) * tile_size;
	float random = hash(cell + 40.0);
	vec3 color = mix(color_a, color_b, mod(cell.x + cell.y, 2.0)) * (0.93 + 0.12 * random);
	if (random < vents) {
		vec2 holes = abs(fract(inside / 0.055) - 0.5);
		float edge = step(max(abs(inside.x), abs(inside.y)), tile_size * 0.4);
		color *= 1.0 - 0.75 * edge * smoothstep(0.34, 0.26, length(holes));
	}
	float patches = noise(p * 1.7) * 0.6 + noise(p * 5.3) * 0.4;
	float path_distance = 100.0;
	for (int i = 0; i < 4; i++) {
		path_distance = min(path_distance, segment(p, paths[i]));
	}
	float wear = 1.0 - smoothstep(0.2, 0.85, path_distance + (patches - 0.5) * 0.55);
	color = mix(color, worn_color, wear * 0.45);
	color *= 1.0 - dirt * (0.55 - 0.7 * patches);
	float seam = smoothstep(tile_size * 0.5 - grout * 1.5, tile_size * 0.5 - grout * 0.5, max(abs(inside.x), abs(inside.y)));
	color = mix(color, grout_color, seam * 0.8);
	ALBEDO = local_normal.y > 0.5 ? color : vec3(0.025);
	ROUGHNESS = mix(0.95, 0.32 + 0.3 * patches, gloss);
	SPECULAR = 0.15 + 0.35 * gloss;
}
