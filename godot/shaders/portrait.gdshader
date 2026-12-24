// Le tableau du Don : la toile garde ses propres lumières, un reflet de vernis glisse dessus
// quand la caméra bouge.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform sampler2D art : source_color, filter_linear_mipmap;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float slope = dot(normalize(VIEW), TANGENT) * 1.6 + 0.55;
	float sheen = 1.0 - smoothstep(0.0, 0.16, abs(UV.x + UV.y * 0.55 - slope));
	ALBEDO = texture(art, UV).rgb * 1.12 + vec3(1.0, 0.93, 0.8) * sheen * 0.07;
}
