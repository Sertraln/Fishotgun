// Lueur ronde additive : au sol (billboard = 0) ou face caméra (billboard = 1).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_add;
#include "res://shaders/curve.gdshaderinc"
global uniform float night_amount;
uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.18, 1.0);
uniform float strength = 0.5;
uniform float day_part = 0.35;
uniform bool billboard = false;
uniform float phase = 0.0;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (billboard) { wp = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y; }
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
}
void fragment() {
	float t = TIME + phase;
	float r = length(UV - 0.5) * 2.0;
	float k = pow(max(0.0, 1.0 - r), 1.7);
	ALBEDO = tint.rgb * k * strength * mix(day_part, 1.0, night_amount) * (0.9 + 0.07 * sin(t * 5.3) + 0.05 * sin(t * 11.7));
}
