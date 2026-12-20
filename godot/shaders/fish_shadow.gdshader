// Ombre de poisson qui nage sous la surface, comme dans Animal Crossing.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform sampler2D shadow_tex : source_color, filter_linear;
uniform float strength = 0.65;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float a = texture(shadow_tex, UV).a;
	ALBEDO = vec3(0.0, 0.08, 0.18);
	ALPHA = a * strength;
}
