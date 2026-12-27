shader_type spatial;
render_mode cull_disabled;
#include "res://office/accidents/window/outside.gdshaderinc"

void fragment() {
	if (seen_height > top) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	ALPHA = albedo.a;
}
