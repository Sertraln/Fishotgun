// Une forme sombre sous la glace (scripts/banquise.gd) : seulement la silhouette de son dessin, qui respire.
shader_type spatial;
render_mode unshaded, depth_draw_never;

#include "res://shaders/curve.gdshaderinc"

uniform sampler2D shape : filter_nearest, repeat_disable;
global uniform vec4 day_tint;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float breath = 1.0 + 0.035 * sin(TIME * 1.1);
	vec2 at = (UV - 0.5) * breath + 0.5;
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0 || texture(shape, at).a < 0.5) {
		discard;
	}
	// Le bord se perd dans la glace.
	float deep = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		deep += texture(shape, at + vec2(cos(a), sin(a)) * 0.03).a / 8.0;
	}
	ALBEDO = vec3(0.30, 0.52, 0.72) * day_tint.rgb;
	ALPHA = deep > 0.95 ? 0.62 : deep > 0.6 ? 0.42 : 0.22;
}
