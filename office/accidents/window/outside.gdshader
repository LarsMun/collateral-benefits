shader_type spatial;
#include "res://office/accidents/window/outside.gdshaderinc"

void fragment() {
	if (seen_height > top) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
}
