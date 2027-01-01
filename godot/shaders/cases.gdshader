// Les neuf cases d'un socle du Papier Alu (scripts/contes/taupinambour.gd). Vu directement : un dessin. Vu dans le
// lac, par l'œil du miroir : le vrai code, si quelqu'un se tient sur la pierre plate.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform vec3 tint = vec3(1.0, 0.3, 0.2);
uniform int shown = 0;
uniform int secret = 0;

varying flat int now;

void vertex() {
	now = in_mirror(INV_VIEW_MATRIX) ? secret : shown;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 q = UV * 3.0;
	ivec2 cell = clamp(ivec2(q), ivec2(0), ivec2(2));
	vec2 off = abs(fract(q) - 0.5);
	bool edge = max(off.x, off.y) > 0.42;
	bool on = ((now >> (cell.y * 3 + cell.x)) & 1) == 1;
	ALBEDO = edge ? vec3(0.10, 0.09, 0.14) : on ? tint : vec3(0.27, 0.27, 0.36);
}
