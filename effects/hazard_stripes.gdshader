shader_type spatial;
// Versleten geel-zwarte waarschuwingsstrepen, op basis van de wereldpositie.

uniform vec3 stripe_color : source_color = vec3(0.75, 0.52, 0.05);
uniform vec3 dark_color : source_color = vec3(0.03, 0.03, 0.03);
uniform float width = 0.28;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float diagonal = world_position.x + world_position.z + world_position.y;
	float stripe = step(0.5, fract(diagonal / (width * 2.0)));
	ALBEDO = mix(dark_color, stripe_color, stripe);
	ROUGHNESS = 0.8;
}
