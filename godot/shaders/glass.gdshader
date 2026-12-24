// Verre à peine teinté (monocle du Don) : une couleur transparente, sans ombre ni contour.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	ALBEDO = tint.rgb * day_tint.rgb;
	ALPHA = tint.a;
}
