shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Soap bubble: only the rim and a highlight are visible.

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 rainbow = 0.5 + 0.5 * cos(6.283 * (vec3(0.0, 0.33, 0.6) + edge * 1.4 + NORMAL.y * 0.4));
	float glint = smoothstep(0.955, 0.985, dot(NORMAL, normalize(vec3(-0.45, 0.6, 0.66))));
	ALBEDO = mix(vec3(0.8, 0.93, 0.97), rainbow, 0.22);
	EMISSION = ALBEDO * (0.12 + glint * 0.9);
	ROUGHNESS = 0.1;
	ALPHA = clamp(0.1 + edge * 0.75 + glint, 0.0, 0.95);
}
