// Eau stylisée de Fishotgun, portée depuis client/assets/shader/water.fsh (version Ursina).
// Motif de cercles animés, pixelisé pour coller au style du jeu.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/curve.gdshaderinc"

// Taille d'une tuile du motif, en mètres du monde.
uniform float tile_size = 16.0;
// Nombre de "pixels" par tuile (effet pixel art).
uniform float pixels_per_tile = 150.0;

#include "res://shaders/water_common.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	// Coordonnées monde : le motif ne dépend pas de la taille du plan d'eau.
	vec2 p = world_pos.xz / tile_size;
	p = floor(p * pixels_per_tile + 0.5) / pixels_per_tile;
	ALBEDO = water(p * 4.0, TIME * speed) * day_tint.rgb;
}
