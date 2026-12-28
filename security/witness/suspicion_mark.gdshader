shader_type spatial;
render_mode unshaded, depth_test_disabled, shadows_disabled, cull_disabled, fog_disabled;
// Oogje dat opengaat naarmate de verdenking oploopt, daarna een uitroepteken.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool alert = false;
uniform vec3 mark_color : source_color = vec3(1.0, 0.68, 0.2);
uniform vec3 back_color : source_color = vec3(0.07, 0.075, 0.085);

void vertex() {
	// Altijd naar de camera gericht, hoe de persoon ook staat.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[1].xyz);
}

float fill(float distance_to_edge) {
	float soft = fwidth(distance_to_edge) + 0.0001;
	return 1.0 - smoothstep(-soft, soft, distance_to_edge);
}

float eye(vec2 p) {
	float opened = mix(0.05, 0.44, amount);
	float lid = abs(p.y) - opened * (1.0 - p.x * p.x / 0.4);
	float outline = fill(lid - 0.05) - fill(lid + 0.07);
	float iris = fill(length(p) - 0.17) * fill(lid);
	return clamp(max(outline, iris), 0.0, 1.0) * fill(abs(p.x) - 0.66);
}

float exclamation(vec2 p) {
	float width = mix(0.08, 0.13, smoothstep(-0.2, 0.55, p.y));
	float bar = max(abs(p.x) - width, abs(p.y - 0.17) - 0.38);
	return max(fill(bar), fill(length(p - vec2(0.0, -0.45)) - 0.12));
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	float r = length(p);
	float ring = fill(abs(r - 0.88) - 0.06);
	// De rand loopt met de klok mee vol.
	float turn = fract(atan(p.x, p.y) / TAU);
	float filled = alert ? 1.0 : step(turn, amount);
	float mark = max(alert ? exclamation(p) : eye(p), ring * filled);
	ALBEDO = mix(back_color, mark_color, mark);
	ALPHA = max(mark, 0.82 * fill(r - 0.94));
}
