shader_type spatial;
// Posters voor de overige ruimtes, in dezelfde stijl als poster.gdshader. De
// tekst eronder is een Label3D.

/// 0: koffiekop. 1: oog. 2: druppel en handen. 3: sigaret met klok.
/// 4: lift omlaag. 5: taart waar één punt uit is. 6: stapel papier.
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

float mask(float d) {
	float w = fwidth(d) + 0.001;
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	// x van -1 tot 1; y van -1.33 (onder) tot 1.33 (boven).
	vec2 p = vec2(UV.x * 2.0 - 1.0, (0.5 - UV.y) * 2.667);
	float picture = mask(box(p, vec2(0.0, 0.48), vec2(0.88, 0.73)));
	vec3 color = mix(paper, ink, picture);
	vec2 q = p - vec2(0.0, 0.48);
	float shape = 1.0;
	float extra = 1.0;
	if (motif == 0) {
		shape = box(q, vec2(-0.05, -0.15), vec2(0.3 + 0.08 * (q.y + 0.4), 0.27));
		shape = min(shape, abs(length(q - vec2(0.32, -0.12)) - 0.16) - 0.045);
		shape = min(shape, box(q, vec2(-0.05, -0.5), vec2(0.5, 0.03)));
		for (int i = 0; i < 3; i++) {
			float x = -0.23 + float(i) * 0.18 + 0.04 * sin(q.y * 14.0);
			extra = min(extra, box(q, vec2(x, 0.36), vec2(0.025, 0.17)));
		}
	} else if (motif == 1) {
		shape = max(length(q - vec2(0.0, -0.42)) - 0.75, length(q - vec2(0.0, 0.42)) - 0.75);
		shape = max(shape, -(length(q) - 0.27));
		extra = length(q) - 0.17;
	} else if (motif == 2) {
		shape = min(line(q, vec2(-0.55, -0.42), vec2(0.0, -0.22)), line(q, vec2(0.55, -0.42), vec2(0.0, -0.22))) - 0.12;
		vec2 d = q - vec2(0.0, 0.24);
		extra = min(length(d) - 0.17, max(abs(d.x) - 0.16 + d.y * 0.44, max(-d.y, d.y - 0.36)));
	} else if (motif == 3) {
		shape = abs(length(q - vec2(0.0, 0.12)) - 0.42) - 0.045;
		shape = min(shape, min(line(q, vec2(0.0, 0.12), vec2(0.0, 0.4)), line(q, vec2(0.0, 0.12), vec2(0.19, 0.04))) - 0.03);
		shape = min(shape, box(q, vec2(-0.1, -0.52), vec2(0.4, 0.055)));
		extra = box(q, vec2(0.42, -0.52), vec2(0.1, 0.055));
	} else if (motif == 4) {
		shape = max(box(q, vec2(0.0), vec2(0.42, 0.55)), -box(q, vec2(0.0), vec2(0.36, 0.49)));
		shape = min(shape, box(q, vec2(0.0), vec2(0.02, 0.5)));
		extra = min(line(q, vec2(0.0, 0.3), vec2(0.0, -0.3)), min(line(q, vec2(0.0, -0.3), vec2(-0.2, -0.08)), line(q, vec2(0.0, -0.3), vec2(0.2, -0.08)))) - 0.055;
	} else if (motif == 5) {
		float angle = atan(q.y, q.x);
		float slice = abs(angle - 0.8) - 0.42;
		shape = max(length(q) - 0.52, -slice);
		vec2 r = q - vec2(0.14, 0.14);
		extra = max(length(r) - 0.5, abs(atan(r.y, r.x) - 0.8) - 0.36);
	} else {
		for (int i = 0; i < 6; i++) {
			shape = min(shape, box(q, vec2(0.05 * sin(float(i) * 2.3), -0.5 + float(i) * 0.15), vec2(0.4, 0.055)));
		}
		extra = box(q, vec2(0.1, 0.46), vec2(0.36, 0.07));
	}
	color = mix(color, paper * 0.9, mask(shape) * picture);
	color = mix(color, accent, mask(extra) * picture);
	color *= 1.0 - 0.25 * smoothstep(0.7, 1.4, length(p * vec2(0.9, 0.75)));
	ALBEDO = color;
	ROUGHNESS = 0.55;
}
