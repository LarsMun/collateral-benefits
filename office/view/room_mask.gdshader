shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_test_disabled, depth_draw_never;
// Lies as a sheet over the whole picture and darkens every pixel that is not in a
// visible room. Works on depth, so with every material and every lamp.

const int MAX_ROOMS = 24;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 dark_color : source_color = vec3(0.0);
uniform float darkness = 0.9;
uniform int room_count = 0;
// Middle (x, z) and half size (x, z) of each room.
uniform vec4 rooms[MAX_ROOMS];
uniform float shown[MAX_ROOMS];
uniform float corridor_shown = 1.0;
// Rectangle around all rooms, and whether you also see what lies outside it.
uniform vec4 building;
uniform float outside_shown = 0.0;
// Distance outside the edge where the dark begins and where it is completely dark.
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
	// Look at the neighbours too: at the edge of a bright lamp MSAA does blend the colour,
	// but not the depth. That would give light edges.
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
	// Tall things disappear completely, otherwise burning lamps keep floating.
	ALPHA = mix(darkness, 1.0, smoothstep(1.4, 2.4, height)) * (1.0 - visible);
}
