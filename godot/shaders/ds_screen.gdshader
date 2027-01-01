shader_type canvas_item;
// Rendu façon Nintendo DS, appliqué à l'image 3D seulement (l'interface est dessinée par-dessus) :
// gros pixels au plus proche voisin, chacun ramené à une couleur de la palette du jeu.
// Entre deux couleurs de la palette, un tramage (petits motifs réguliers) simule la nuance.

#include "res://shaders/dither.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// Couleur de la palette pour chaque couleur d'écran (tools/palette.py) : 8 x 8 cases de bleu,
// rouge en largeur et vert en hauteur dans chaque case.
uniform sampler2D palette : filter_nearest, repeat_disable;
// Côté d'un gros pixel en pixels d'écran : toujours entier, sinon ils n'ont pas tous la même taille.
uniform int block = 2;
// L'air de la zone (scripts/airs.gd) : force des couleurs, teinte, et la chaleur qui fait trembler le lointain.
uniform float vivid = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float heat = 0.0;
// Hauteur de l'horizon à l'écran, de 0 (en haut) à 1.
uniform float horizon = 0.4;

// En dessous de cette part de la seconde couleur, l'aplat reste uni : pas de points isolés.
const float PLAIN = 0.12;

vec3 nearest(vec3 c) {
	ivec3 level = ivec3(clamp(c, 0.0, 1.0) * 63.0 + 0.5);
	ivec2 cell = ivec2(level.b % 8, level.b / 8) * 64 + level.rg;
	return texelFetch(palette, cell, 0).rgb;
}

void fragment() {
	// On lit un seul pixel, sans filtre. Lire au milieu d'un gros pixel tomberait entre quatre
	// pixels d'écran, et la carte graphique renverrait leur moyenne.
	ivec2 big = ivec2(FRAGCOORD.xy) / block;
	ivec2 at = big * block + block / 2;
	if (heat > 0.01) {
		float row = float(big.y);
		float far = heat * (1.0 - smoothstep(0.02, 0.10, abs(SCREEN_UV.y - horizon - 0.02)));
		at.x += int(floor((sin(row * 0.55 - TIME * 5.0) + 0.6 * sin(row * 0.23 + TIME * 3.1)) * 1.1 * far + 0.5)) * block;
	}
	vec3 c = texelFetch(screen_tex, clamp(at, ivec2(0), textureSize(screen_tex, 0) - 1), 0).rgb;
	c = clamp(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, vivid) * tint, 0.0, 1.0);
	vec3 first = nearest(c);
	// Seconde couleur : celle de l'autre côté de la vraie teinte. Sa part dans le motif dépend
	// de l'écart entre la vraie teinte et la première couleur.
	vec3 way = nearest(c + (c - first) * 2.0) - first;
	float part = dot(c - first, way) / max(dot(way, way), 0.00001);
	bool second = part > PLAIN && dither_at(big) < part;
	COLOR = vec4(second ? first + way : first, 1.0);
}
