shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_test_disabled, depth_draw_never;
// Ligt als vel over het hele beeld en verduistert elke pixel die niet in een
// zichtbare ruimte ligt. Werkt op diepte, dus met elk materiaal en elke lamp.

const int MAX_ROOMS = 24;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 dark_color : source_color = vec3(0.0);
uniform float darkness = 0.9;
uniform int room_count = 0;
// Midden (x, z) en halve maat (x, z) van elke ruimte.
uniform vec4 rooms[MAX_ROOMS];
uniform float shown[MAX_ROOMS];
uniform float corridor_shown = 1.0;
// Rechthoek om alle ruimtes heen, en of je ook ziet wat daarbuiten ligt.
uniform vec4 building;
uniform float outside_shown = 0.0;
// Afstand buiten de rand waar het donker begint en waar het helemaal donker is.
uniform vec2 edge = vec2(0.17, 0.5);

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 world_at(vec2 uv, mat4 to_view, mat4 to_world) {
	vec4 view = to_view * vec4(uv * 2.0 - 1.0, textureLod(depth_texture, uv, 0.0).r, 1.0);
	return (to_world * vec4(view.xyz / view.w, 1.0)).xyz;
}

void fragment() {
	vec3 world = world_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	// Kijk ook naar de buren: aan de rand van een felle lamp mengt MSAA de kleur
	// wel, maar de diepte niet. Dat zou lichte randjes geven.
	float height = world.y;
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	height = max(height, world_at(SCREEN_UV + vec2(pixel.x, 0.0), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX).y);
	height = max(height, world_at(SCREEN_UV - vec2(pixel.x, 0.0), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX).y);
	height = max(height, world_at(SCREEN_UV + vec2(0.0, pixel.y), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX).y);
	height = max(height, world_at(SCREEN_UV - vec2(0.0, pixel.y), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX).y);
	vec2 point = world.xz;
	float visible = 0.0;
	float nearest = 1e6;
	for (int i = 0; i < room_count; i++) {
		vec2 away = abs(point - rooms[i].xy) - rooms[i].zw;
		float outside = max(away.x, away.y);
		nearest = min(nearest, outside);
		visible = max(visible, shown[i] * (1.0 - smoothstep(edge.x, edge.y, outside)));
	}
	vec2 beyond = abs(point - building.xy) - building.zw;
	float corridor = min(corridor_shown, max(outside_shown, 1.0 - smoothstep(-0.35, -0.1, max(beyond.x, beyond.y))));
	visible = max(visible, corridor * (1.0 - smoothstep(edge.x, edge.y, -nearest)));
	ALBEDO = dark_color;
	// Hoge dingen verdwijnen helemaal, anders blijven brandende lampen zweven.
	ALPHA = mix(darkness, 1.0, smoothstep(1.4, 2.4, height)) * (1.0 - visible);
}
