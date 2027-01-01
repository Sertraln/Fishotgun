// Une vague de lave qui déferle (scripts/boss/surge.gd), et les coulées de l'éruption : des plaques de croûte qui
// montent vers la crête, la lave vive dans les joints, une crête chauffée à blanc, une frange déchirée au-dessus.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/tones.gdshaderinc"

uniform sampler2D mosaic : filter_nearest, repeat_enable;
// Gros pixels par mètre.
uniform float grain = 9.0;
// Vitesse à laquelle les plaques montent, en mètres par seconde.
uniform float climb = 3.0;
// De combien la surface ondule.
uniform float swell = 0.16;
// Ce qui est déjà coulé, pour les coulées : on ne voit rien au-delà de tant de mètres.
uniform float reach = 1000.0;
varying vec2 at;     // mètres : le long de la vague, le long de son profil
varying float up;    // 0 au pied, 1 à la crête
varying float fringe; // 0 à la crête, 1 au bout de la frange ; négatif : la vague elle-même

void vertex() {
	at = UV;
	up = UV2.x;
	fringe = UV2.y;
	float roll = 0.5 * sin(UV.x * 0.9 + TIME * 3.1) + 0.3 * sin(UV.x * 2.3 - TIME * 4.7) + 0.2 * sin(UV.x * 4.1 + TIME * 6.0);
	VERTEX.y *= 1.0 + swell * roll;
	VERTEX.z += swell * 1.6 * roll * up;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

vec4 cell(vec2 px) {
	return texelFetch(mosaic, ivec2(mod(floor(px), 256.0)), 0);
}

void fragment() {
	vec2 px = floor(at * grain);
	if (at.y > reach + 0.8 * sin(at.x * 2.0) + 0.4 * sin(at.x * 5.3)) {
		discard;
	}
	float ragged = 0.55 * sin(px.x * 0.31 + TIME * 7.0) + 0.45 * sin(px.x * 0.83 - TIME * 11.0);
	if (fringe >= 0.0) {
		// Des langues de lave arrachées par la course.
		if (fringe > 0.45 + 0.45 * ragged) {
			discard;
		}
		ALBEDO = fringe < 0.16 ? vec3(1.0, 0.97, 0.80) : fringe < 0.42 ? vec3(1.0, 0.83, 0.36) : vec3(0.95, 0.50, 0.16);
	} else {
		vec4 s = cell(px * 1.9 - vec2(0.0, floor(climb * grain * TIME)));
		float joint = s.r * 25.5;
		float luck = fract(s.g * 11.7);
		float hot = up + 0.10 * ragged * up;
		vec3 plate = hot > 0.80 ? vec3(1.0, 0.68, 0.20) : hot > 0.52 ? vec3(0.93, 0.43, 0.13) : hot > 0.2 ? vec3(0.76, 0.24, 0.10) : vec3(0.50, 0.12, 0.09);
		// Quelques plaques déjà figées, de moins en moins vers la crête.
		plate = luck < 0.34 * (1.0 - hot) ? plate * 0.52 : plate;
		vec3 live = hot > 0.72 ? vec3(1.0, 0.93, 0.62) : vec3(1.0, 0.74, 0.26);
		ALBEDO = hot > 0.97 ? vec3(1.0, 0.97, 0.80) : joint < 1.0 + 2.4 * hot ? live : plate;
	}
	ALBEDO = dye(ALBEDO);
}
