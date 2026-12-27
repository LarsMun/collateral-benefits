shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// Plas met een grillige rand en eventueel schuim. Maten in meters.

uniform vec4 tint : source_color = vec4(0.45, 0.6, 0.7, 0.55);
uniform float foam = 0.0;
uniform float dryness = 0.0;
uniform float live = 0.0;
// Midden (x, z) en straal van wat er nu ligt.
uniform vec3 spot = vec3(0.0, 0.0, 1.0);
uniform float seed = 0.0;

varying vec2 place;

vec2 hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell).x, hash(cell + vec2(1, 0)).x, f.x),
			mix(hash(cell + vec2(0, 1)).x, hash(cell + vec2(1, 1)).x, f.x), f.y);
}

float layers(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.15;
}

// Rand van bellen: x is de afstand tot het midden, y een getal per bel.
vec2 bubbles(vec2 p) {
	vec2 cell = floor(p);
	vec2 best = vec2(9.0, 0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 other = cell + vec2(float(x), float(y));
			vec2 random = hash(other);
			float size = 0.35 + 0.4 * random.y;
			float away = length(other + 0.2 + 0.6 * random - p) / size;
			if (away < best.x) {
				best = vec2(away, random.x);
			}
		}
	}
	return best;
}

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	vec2 wander = place * 1.7 + seed;
	float edge = spot.z * (1.0 - 0.2 * noise(wander) - 0.06 * noise(wander * 3.0));
	float inside = edge - length(place - spot.xy);
	float wet = smoothstep(0.0, 0.025, inside);
	float patches = layers(place * 2.6 + seed);
	wet *= smoothstep(dryness * 0.8 - 0.12, dryness * 0.8, patches + 0.02);

	// Schuim ligt in slierten en hoopt zich op aan de rand.
	vec2 drift = place * 1.5 - seed + vec2(TIME * 0.02, TIME * 0.013);
	float amount = layers(drift + 0.8 * vec2(noise(place * 2.0), noise(place.yx * 2.0 + 5.0)));
	amount += 0.22 * smoothstep(0.3, 0.05, inside);
	float limit = mix(1.3, 0.42, foam) + dryness * 0.35;
	float froth = foam > 0.0 ? smoothstep(limit, limit + 0.07, amount) : 0.0;
	vec2 fine = bubbles(place * 16.0 + seed);
	vec2 large = bubbles(place * 6.5 - seed);
	float cells = 0.6 + 0.4 * smoothstep(1.0, 0.35, fine.x);
	// Losse bellen op het open water: een dun randje met een glimplek.
	float loose = foam > 0.0 && large.y > 0.45 ? 1.0 : 0.0;
	float ring = loose * smoothstep(0.72, 0.86, large.x) * smoothstep(1.0, 0.9, large.x) * (1.0 - froth);

	float rim = smoothstep(0.07, 0.02, inside);
	vec3 water = tint.rgb * (0.85 + 0.3 * patches);
	vec3 suds = vec3(0.52, 0.6, 0.62) * cells * (0.75 + 0.5 * patches);
	ALBEDO = mix(water + rim * 0.12, suds, max(froth, ring * 0.8));
	ALPHA = wet * mix(tint.a, 0.95, max(froth, ring * 0.7));
	ROUGHNESS = mix(0.06, 0.55, froth);
	SPECULAR = 0.6;
	vec2 ripple = vec2(noise(place * 7.0 + TIME * 0.25), noise(place * 7.0 - TIME * 0.2 + 9.0)) - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ripple.x, 0.0, ripple.y, 0.0)).xyz * 0.22);
	// Schuim is ook in een donkere ruimte te zien.
	EMISSION = suds * max(froth, ring) * 0.12;
	float jolt = 0.7 + 0.3 * noise(vec2(TIME * 30.0, seed));
	EMISSION += live * jolt * vec3(0.4, 0.75, 1.0) * wet;
}
