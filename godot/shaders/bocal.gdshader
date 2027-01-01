// Du vrai verre : on voit au travers, il se marque sur les bords, et la lumière y laisse deux grands reflets nets.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform vec4 tint : source_color = vec4(0.75, 0.93, 1.0, 1.0);
// Ce que le verre garde de lumière en son milieu.
uniform float body = 0.10;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - abs(dot(n, normalize(VIEW)));
	float a = edge > 0.80 ? 0.72 : edge > 0.62 ? 0.36 : body;
	vec3 col = edge > 0.80 ? tint.rgb * 0.82 : tint.rgb;
	if (FRONT_FACING) {
		// Une longue bande à gauche, coupée par une fenêtre, et son écho mince à droite.
		if (abs(n.x + 0.58) < 0.085 && abs(n.y) < 0.35 && abs(fract(UV.y * 1.0) - 0.62) > 0.03) {
			col = vec3(1.0);
			a = 0.80;
		} else if (abs(n.x + 0.40) < 0.022 && abs(n.y) < 0.35) {
			col = vec3(1.0);
			a = 0.60;
		} else if (abs(n.x - 0.66) < 0.035 && abs(n.y) < 0.35) {
			col = vec3(1.0);
			a = 0.45;
		}
	} else {
		a *= 0.55;
	}
	ALBEDO = col * day_tint.rgb;
	ALPHA = a;
}
