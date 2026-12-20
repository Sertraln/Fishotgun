// Ombre ronde sous les personnages et les arbres, comme dans Animal Crossing.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform float strength = 0.35;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.05, 0.08, 0.12);
	ALPHA = (1.0 - smoothstep(0.7, 1.0, r)) * strength;
}
