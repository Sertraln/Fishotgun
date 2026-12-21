shader_type canvas_item;
// Rendu façon Nintendo DS, appliqué à l'image 3D seulement (l'interface est dessinée par-dessus) :
// basse résolution agrandie sans lissage, couleurs sur 5 bits par canal avec un léger tramage.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// Taille d'un « gros pixel » en pixels d'écran (1 = pleine résolution).
uniform float block = 3.0;
// Force du tramage, en fraction d'un pas de couleur 5 bits.
uniform float dither = 0.75;

const float LEVELS = 31.0;

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 cell = floor(FRAGCOORD.xy / block);
	vec2 uv = (cell + 0.5) * block / screen;
	vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
	c += bayer4(cell) * dither / LEVELS;
	c = floor(clamp(c, 0.0, 1.0) * LEVELS + 0.5) / LEVELS;
	COLOR = vec4(c, 1.0);
}
