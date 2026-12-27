shader_type spatial;
// Lopende band met pijlen langs de lokale X-as. "offset" laat hem lopen.

uniform float offset = 0.0;
uniform vec3 belt_color : source_color = vec3(0.06, 0.06, 0.065);
uniform vec3 arrow_color : source_color = vec3(0.7, 0.48, 0.06);
uniform float glow : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float along = local_position.x - offset;
	float across = abs(local_position.z);
	float seam = step(0.06, fract(along / 0.4));
	float chevron = fract((along + across) / 1.2);
	float arrow = step(0.78, chevron) * step(across, 0.55);
	ALBEDO = mix(belt_color * (0.5 + 0.5 * seam), arrow_color, arrow);
	EMISSION = arrow_color * arrow * glow * 0.6;
	ROUGHNESS = 0.8;
}
