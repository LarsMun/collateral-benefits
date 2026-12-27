shader_type spatial;
// Motivatieposter: een vlak met een simpele voorstelling. De tekst is een Label3D.

/// 0: organogram met een leeg vakje. 1: grote stip naast weggestreepte stippen.
/// 2: een poppetje dat stap voor stap een vinkje wordt.
uniform int motif = 0;
uniform vec3 paper : source_color = vec3(0.76, 0.72, 0.58);
uniform vec3 ink : source_color = vec3(0.10, 0.16, 0.17);
uniform vec3 accent : source_color = vec3(0.72, 0.50, 0.16);

float box(vec2 p, vec2 center, vec2 half_size) {
	vec2 d = abs(p - center) - half_size;
	return max(d.x, d.y);
}

float line(vec2 p, vec2 a, vec2 b) {
	float h = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	return length(p - a - (b - a) * h);
}

float person(vec2 p, vec2 c, float size) {
	float head = length(p - c - vec2(0.0, size * 0.75)) - size * 0.33;
	float body = max(length(p - c + vec2(0.0, size * 0.35)) - size * 0.68, -(p.y - c.y + size * 0.45));
	return min(head, body);
}

float mask(float d) {
	float w = fwidth(d) + 0.001;
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	// x van -1 tot 1; y van -1.33 (onder) tot 1.33 (boven).
	vec2 p = vec2(UV.x * 2.0 - 1.0, (0.5 - UV.y) * 2.667);
	vec3 color = paper;
	float picture = mask(box(p, vec2(0.0, 0.48), vec2(0.88, 0.73)));
	color = mix(color, ink, picture);
	float shape = 1.0;
	float extra = 1.0;
	if (motif == 0) {
		shape = box(p, vec2(0.0, 0.92), vec2(0.2, 0.12));
		shape = min(shape, box(p, vec2(0.0, 0.66), vec2(0.018, 0.18)));
		shape = min(shape, box(p, vec2(0.0, 0.5), vec2(0.57, 0.018)));
		shape = min(shape, box(p, vec2(-0.55, 0.4), vec2(0.018, 0.1)));
		shape = min(shape, box(p, vec2(0.0, 0.4), vec2(0.018, 0.1)));
		shape = min(shape, box(p, vec2(0.55, 0.4), vec2(0.018, 0.1)));
		shape = min(shape, box(p, vec2(-0.55, 0.17), vec2(0.2, 0.14)));
		shape = min(shape, box(p, vec2(0.55, 0.17), vec2(0.2, 0.14)));
		extra = abs(box(p, vec2(0.0, 0.17), vec2(0.19, 0.13))) - 0.018;
	} else if (motif == 1) {
		shape = min(person(p, vec2(-0.6, 0.38), 0.2), person(p, vec2(-0.1, 0.38), 0.2));
		extra = person(p, vec2(0.5, 0.45), 0.33);
		float cut = min(line(p, vec2(-0.82, 0.12), vec2(-0.38, 0.7)), line(p, vec2(-0.32, 0.12), vec2(0.12, 0.7)));
		shape = max(shape, 0.055 - cut);
		shape = min(shape, cut - 0.022);
	} else {
		for (int i = 0; i < 4; i++) {
			float x = -0.63 + float(i) * 0.42;
			float height = 0.42 - float(i) * 0.13;
			shape = min(shape, box(p, vec2(x, -0.1 + height), vec2(0.15, height)));
		}
		extra = min(line(p, vec2(-0.66, 1.0), vec2(0.6, 0.42)), line(p, vec2(0.6, 0.42), vec2(0.36, 0.39)));
		extra = min(extra, line(p, vec2(0.6, 0.42), vec2(0.47, 0.62))) - 0.035;
	}
	color = mix(color, paper * 0.9, mask(shape) * picture);
	color = mix(color, accent, mask(extra) * picture);
	// Verbleekte rand.
	color *= 1.0 - 0.25 * smoothstep(0.7, 1.4, length(p * vec2(0.9, 0.75)));
	ALBEDO = color;
	ROUGHNESS = 0.55;
}
