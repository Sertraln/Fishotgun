// Planche d'images de l'éclaboussure, partagée par l'écume et la gerbe.
#include "res://shaders/ds_tex.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
const float MOONLIT = 0.22;   // la nuit, l'écume reste plus claire que l'eau
uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec2 frames = vec2(4.0, 2.0);
// De 0 à 1, menée par le script.
uniform float age = 0.0;
// Dessin retourné de gauche à droite, pour varier.
uniform bool flipped = false;

vec4 drawing(vec2 uv) {
	float frame = min(floor(age * frames.x * frames.y), frames.x * frames.y - 1.0);
	if (flipped) {
		uv.x = 1.0 - uv.x;
	}
	return crisp(sheet, (vec2(mod(frame, frames.x), floor(frame / frames.x)) + uv) / frames);
}

vec3 splash_light() {
	return day_tint.rgb + MOONLIT * night_amount;
}
