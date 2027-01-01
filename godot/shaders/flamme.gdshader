// Une flamme vivante (la Braise éternelle, le feu de la plume) : des couches nettes en gros pixels, du rouge au blanc.
// Elle se jette d'un côté puis de l'autre pour sortir de sa cage, et des langues passent entre les barreaux.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
#include "res://shaders/panneau.gdshaderinc"
// Gros pixels sur la largeur.
uniform float grain = 56.0;
uniform float phase = 0.0;
// De quel côté elle se jette, et de combien : -1 à gauche, 1 à droite (AnimationPlayer de la scène).
uniform float lunge = 0.0;
// Elle s'étire vers le haut.
uniform float leap = 0.0;
// Ses deux yeux ; 0 : une simple flamme. look : où elle regarde.
uniform float eyes = 1.0;
uniform vec2 look = vec2(0.0);
// Plus près de la caméra, en mètres : une langue qui passe devant les barreaux.
uniform float ahead = 0.0;
// Décalée de côté, sur l'image.
uniform float aside = 0.0;
uniform vec4 cold : source_color = vec4(0.65, 0.12, 0.12, 1.0);
uniform vec4 warm : source_color = vec4(0.93, 0.33, 0.10, 1.0);
uniform vec4 bright : source_color = vec4(1.0, 0.62, 0.15, 1.0);
uniform vec4 heart : source_color = vec4(1.0, 0.90, 0.45, 1.0);

void vertex() {
	vec3 wp = panneau(VERTEX.xy, MODEL_MATRIX, INV_VIEW_MATRIX, true, PROJECTION_MATRIX[3][3] > 0.5);
	wp += (normalize(INV_VIEW_MATRIX[3].xyz - wp) * ahead + INV_VIEW_MATRIX[0].xyz * aside) * length(MODEL_MATRIX[1].xyz);
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float t = TIME + phase;
	vec2 uv = (floor(UV * grain) + 0.5) / grain;
	vec2 p = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y);
	// Tout le corps penche, et la pointe traîne derrière.
	float lean = lunge * (0.62 * p.y - 0.55 * p.y * p.y) + 0.10 * sin(t * 3.1 - p.y * 5.0) * p.y;
	float x = p.x - lean;
	float n = bruit(vec3(x * 3.2, p.y * 3.4 - t * 2.3, t * 0.7)) - 0.5;
	float fine = bruit(vec3(x * 7.5, p.y * 7.0 - t * 4.1, t * 1.1 + 9.0)) - 0.5;
	float high = 0.80 + 0.17 * leap + 0.06 * sin(t * 5.3);
	float y = p.y / high;
	// La goutte : large et ronde en bas, effilée en haut.
	float body = 0.52 * sqrt(clamp(y * 5.5, 0.0, 1.0)) * pow(clamp(1.0 - y, 0.0, 1.0), 0.72) * (1.0 + 0.10 * sin(t * 7.0));
	// Trois mèches, qui se détachent tour à tour.
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float run = fract(t * 0.62 + f * 0.333);
		float at = (f - 1.0) * 0.30 + 0.10 * sin(t * 2.0 + f * 2.1);
		float top = 0.55 + run * 0.55;
		float lick = (1.0 - run) * 0.17 * smoothstep(top, top - 0.42, p.y) * smoothstep(0.15, 0.4, p.y);
		body = max(body, lick + 0.10 - abs(x - at * (1.0 - 0.3 * p.y)) * 0.75);
	}
	float f = (body - abs(x)) * 2.4 + n * (0.45 + 0.8 * p.y) + fine * 0.35 * p.y;
	if (p.y < 0.03 || f < 0.0) {
		discard;
	}
	float core = f + 0.55 * exp(-x * x * 9.0 - (p.y - 0.24) * (p.y - 0.24) * 10.0);
	vec3 c = core < 0.20 ? cold.rgb : core < 0.52 ? warm.rgb : core < 0.92 ? bright.rgb : core < 1.34 ? heart.rgb : vec3(1.0, 0.98, 0.84);
	if (eyes > 0.0) {
		// Deux yeux d'encre, comme ceux des lapins ; elle cligne.
		vec2 e = vec2(abs(x - 0.05 * look.x - 0.10 * lunge) - 0.145, p.y - 0.31 - 0.04 * look.y - 0.03 * leap);
		float shut = step(0.955, fract(t * 0.31)) + step(0.975, fract(t * 0.31 + 0.07));
		float tall = mix(0.085, 0.016, clamp(shut, 0.0, 1.0)) * (1.0 + 0.25 * leap);
		if (length(e / vec2(0.052, tall)) < 1.0) {
			c = vec3(0.23, 0.10, 0.13);
			if (shut < 0.5 && length((e - vec2(0.012, 0.030)) / vec2(0.020, 0.026)) < 1.0) {
				c = vec3(1.0, 0.97, 0.86);
			}
		}
		// La bouche s'ouvre quand elle pousse.
		vec2 m = vec2(x - 0.05 * look.x - 0.10 * lunge, p.y - 0.185);
		float open = 0.018 + 0.05 * max(abs(lunge), leap);
		if (length(m / vec2(0.052, open)) < 1.0) {
			c = vec3(0.42, 0.10, 0.12);
		}
	}
	ALBEDO = c;
}
