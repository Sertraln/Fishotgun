shader_type canvas_item;
// Rendu façon Nintendo DS, appliqué à l'image 3D seulement (l'interface est dessinée par-dessus) :
// gros pixels au plus proche voisin, chacun ramené à la couleur la plus proche de la palette du jeu.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// Couleur de la palette pour chaque couleur d'écran (tools/palette.py) : 8 x 8 cases de bleu,
// rouge en largeur et vert en hauteur dans chaque case.
uniform sampler2D palette : filter_nearest, repeat_disable;
// Côté d'un gros pixel en pixels d'écran : toujours entier, sinon ils n'ont pas tous la même taille.
uniform int block = 2;

void fragment() {
	// On lit un seul pixel, sans filtre. Lire au milieu d'un gros pixel tomberait entre quatre
	// pixels d'écran, et la carte graphique renverrait leur moyenne.
	ivec2 at = ivec2(FRAGCOORD.xy) / block * block + block / 2;
	vec3 c = texelFetch(screen_tex, min(at, textureSize(screen_tex, 0) - 1), 0).rgb;
	ivec3 level = ivec3(clamp(c, 0.0, 1.0) * 63.0 + 0.5);
	ivec2 cell = ivec2(level.b % 8, level.b / 8) * 64 + level.rg;
	COLOR = vec4(texelFetch(palette, cell, 0).rgb, 1.0);
}
