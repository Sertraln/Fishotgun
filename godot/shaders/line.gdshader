shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
uniform float width = 2.4;
void vertex() {
	vec3 wp = curve_world((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX);
	vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	vec3 normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec2 dir = normal.xy / max(length(normal.xy), 0.001);
	p.xy += dir * width * 2.0 * min(p.w, 14.0) / VIEWPORT_SIZE;
	p.z -= 0.00015;
	POSITION = p;
}
void fragment() {
	ALBEDO = vec3(0.028,0.10,0.17);
}
