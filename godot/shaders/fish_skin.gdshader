// Dessin d'un poisson avec sa mutation, tel quel (sans bord d'autocollant).
shader_type canvas_item;
#include "res://shaders/skins.gdshaderinc"
uniform int skin = 0;

void fragment() {
	COLOR.rgb = reskin(COLOR.rgb, skin, UV * 128.0, TIME);
}
