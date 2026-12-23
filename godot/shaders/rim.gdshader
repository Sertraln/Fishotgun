shader_type canvas_item;
render_mode unshaded;
// Liseré tramé en gros pixels au bord de l'écran : rouge et battant quand il ne reste plus de cœur,
// à la couleur de la rareté quand une belle prise mord.
#include "res://shaders/dither.gdshaderinc"

const float CELL = 6.0;
uniform vec2 screen = vec2(1280.0, 720.0);
// 0 : invisible, 1 : plein.
uniform float strength = 0.0;
// Largeur du liseré, en pixels : au repos, et ce qu'un battement de cœur y ajoute.
uniform float width = 24.0;
uniform float swell = 26.0;
uniform vec3 light : source_color = vec3(0.82, 0.2, 0.2);
uniform vec3 shade : source_color = vec3(0.52, 0.09, 0.15);

float bump(float x) {
	return max(0.0, 1.0 - x * x);
}

void fragment() {
	vec2 cell = floor(UV * screen / CELL);
	vec2 p = (cell + 0.5) * CELL;
	vec2 gap = min(p, screen - p);
	// Deux coups rapprochés puis un silence : un battement de cœur.
	float now = fract(TIME * 0.95);
	float thump = max(bump((now - 0.12) * 8.0), 0.7 * bump((now - 0.36) * 8.0));
	float near = 1.0 - min(gap.x, gap.y) / ((width + swell * thump) * max(strength, 0.01));
	float grain = dither_at(ivec2(cell));
	COLOR = near > 0.6 + 0.4 * grain ? vec4(shade, 1.0) : near > 0.75 * grain ? vec4(light, 1.0) : vec4(0.0);
	COLOR *= step(0.01, strength);
}
