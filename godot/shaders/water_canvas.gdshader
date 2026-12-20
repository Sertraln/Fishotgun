// Eau vue de dessus pour l'écran de pêche : même motif que l'eau du monde, en 2D.
shader_type canvas_item;

// Taille d'une tuile du motif, en pixels d'écran.
uniform float tile_px = 640.0;
uniform float pixels_per_tile = 160.0;

#include "res://shaders/water_common.gdshaderinc"

void fragment() {
	vec2 p = FRAGCOORD.xy / tile_px;
	p = floor(p * pixels_per_tile + 0.5) / pixels_per_tile;
	COLOR = vec4(water(p * 4.0, TIME * speed) * day_tint.rgb, 1.0);
}
