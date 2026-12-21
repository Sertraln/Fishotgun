// Matériau lumineux (non éclairé) des décors faits de formes simples, avec la
// courbure du monde en rouleau. Gère la transparence pour les bulles et les vitres.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform vec4 albedo_col : source_color = vec4(1.0);

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	ALBEDO = albedo_col.rgb;
	ALPHA = albedo_col.a;
}
