shader_type spatial;
render_mode cull_disabled;
// Vel papier met aan elke kant een afdruk uit CopyPrint.

uniform sampler2D print_texture : source_color, filter_linear;
// Uitsnede van de voorkant; de achterkant ligt een halve afbeelding verder.
uniform vec4 crop = vec4(0.11, 0.06, 0.28, 0.39);
uniform vec4 paper : source_color = vec4(0.86, 0.86, 0.81, 1.0);
uniform float margin = 0.045;

void fragment() {
	vec2 uv = FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y);
	vec4 print = texture(print_texture, crop.xy + vec2(FRONT_FACING ? 0.0 : 0.5, 0.0) + uv * crop.zw);
	vec2 edge = min(uv, 1.0 - uv);
	float inside = step(margin, min(edge.x, edge.y * 1.4));
	// Een grijzig vlak achter hem, zoals bij een kopie met de klep open.
	vec3 ground = mix(paper.rgb, paper.rgb * vec3(0.15, 0.23, 0.25), inside * (1.0 - 0.3 * uv.y));
	ALBEDO = mix(ground, print.rgb, print.a * inside);
	ROUGHNESS = 0.9;
}
