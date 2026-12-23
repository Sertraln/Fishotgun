// L'appât qui coule : un dessin face à la caméra, avalé peu à peu par la couleur de l'eau.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform sampler2D art : source_color, filter_nearest, repeat_disable;
// 0 = à la surface, 1 = disparu.
uniform float sink = 0.0;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	// L'eau tord le dessin, par lignes entières de pixels.
	vec2 uv = UV;
	float row = floor(uv.y * 32.0);
	uv.x += floor(sin(row * 0.7 + TIME * 5.0) * 1.6 * min(1.0, sink * 5.0) + 0.5) / 32.0;
	vec4 c = texture(art, uv);
	if (c.a < 0.5 || uv.x < 0.0 || uv.x > 1.0) {
		discard;
	}
	ALBEDO = mix(c.rgb, vec3(0.13, 0.36, 0.55), min(0.85, sink * 1.2)) * day_tint.rgb;
	ALPHA = 1.0 - sink * sink;
}
