// L'ombre du Croque-Magma sous la lave (scripts/boss/) : la silhouette de son dessin, en gros pixels, qui ondule.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/tones.gdshaderinc"

uniform sampler2D shape : filter_nearest, repeat_disable;
// 0 : tout au fond, invisible ; 1 : juste sous la surface.
uniform float near = 0.0;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

float solid(vec2 at) {
	return at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0 ? 0.0 : step(0.5, texture(shape, at).a);
}

void fragment() {
	vec2 at = (floor(UV * 72.0) + 0.5) / 72.0;
	at.y += 0.018 * sin(TIME * 5.0 + at.x * 14.0);
	at = (at - 0.5) * 1.15 + 0.5;
	float deep = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		deep += solid(at + vec2(cos(a), sin(a)) * 0.035) / 8.0;
	}
	if (deep < 0.2) {
		discard;
	}
	// Le bord rougeoie, le cœur est presque noir.
	ALBEDO = deep > 0.9 ? vec3(0.13, 0.02, 0.03) : vec3(0.42, 0.07, 0.03);
	ALBEDO = dyed ? dye_low * (deep > 0.9 ? 0.25 : 0.6) : ALBEDO;
	ALPHA = near * (deep > 0.9 ? 0.88 : 0.6);
}
