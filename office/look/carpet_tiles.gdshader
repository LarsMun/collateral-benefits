shader_type spatial;
// Dreary carpet tiles with wear. All positions are relative to the
// middle of the floor, in metres (x, z).

uniform vec3 tile_color : source_color = vec3(0.255, 0.27, 0.265);
uniform vec3 alt_color : source_color = vec3(0.235, 0.25, 0.247);
uniform vec3 worn_color : source_color = vec3(0.56, 0.53, 0.45);
uniform vec3 stain_color : source_color = vec3(0.085, 0.07, 0.055);
uniform float tile_size = 0.5;
/// Walkways as line segments: from (x, z) to (x, z).
uniform vec4 paths[6];
uniform float path_width = 0.62;
/// Stains: x, z, radius.
uniform vec3 stains[4];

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
	vec2 inside = abs(fract(p / tile_size) - 0.5);
	float random = hash(cell + 40.0);
	// Tiles are laid alternately rotated; a single one was replaced at some point.
	float turned = mod(cell.x + cell.y, 2.0);
	vec3 color = mix(tile_color, alt_color, turned) * (0.95 + 0.1 * random);
	color = mix(color, tile_color * vec3(1.18, 1.12, 0.95), step(0.965, random));
	float ribs = turned > 0.5 ? p.x : p.y;
	color *= 0.95 + 0.05 * sin(ribs * 90.0);

	float patches = noise(p * 1.7) * 0.6 + noise(p * 5.3) * 0.4;
	float distance_to_path = 100.0;
	for (int i = 0; i < 6; i++) {
		distance_to_path = min(distance_to_path, segment(p, paths[i]));
	}
	float wear = 1.0 - smoothstep(path_width * 0.35, path_width * 1.25, distance_to_path + (patches - 0.5) * 0.55);
	color = mix(color, worn_color * (0.92 + 0.12 * random), wear * 0.8);
	color *= 0.8 + 0.3 * patches;

	for (int i = 0; i < 4; i++) {
		float d = length(p - stains[i].xy) / max(stains[i].z, 0.001) + (patches - 0.5) * 0.7;
		float ring = smoothstep(0.7, 0.92, d) * (1.0 - smoothstep(0.95, 1.05, d));
		float fill = 1.0 - smoothstep(0.9, 1.05, d);
		color = mix(color, stain_color, max(fill * 0.5, ring * 0.55));
	}

	float seam = smoothstep(0.478, 0.492, max(inside.x, inside.y));
	color *= 1.0 - 0.25 * seam;
	ALBEDO = local_normal.y > 0.5 ? color : vec3(0.025);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
