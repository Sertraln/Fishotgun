// La cendre du volcan, et les étincelles qui la remplacent (scripts/cendres.gd) : une boîte de flocons qui suit la caméra de
// chaque vue. INSTANCE_CUSTOM : xyz = place dans la boîte, w = taille d'un flocon, ou plus de 1 pour une étincelle.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
/** Part de cendre et part d'étincelles, de 0 à 1. */
uniform float ash = 0.0;
uniform float spark = 0.0;
/** 0 : image fixe (mouvements réduits). */
uniform float alive = 1.0;
const vec3 BOX = vec3(26.0, 13.0, 26.0);
varying float pick;
varying flat int gold;

void vertex() {
	vec4 it = INSTANCE_CUSTOM;
	gold = it.w > 1.0 ? 1 : 0;
	pick = fract(it.x * 17.0 + it.z * 5.0);
	float t = TIME * alive;
	float a = t * (0.5 + pick) + it.y * 40.0;
	vec3 at = it.xyz * BOX + vec3(sin(a) * 0.45, 0.0, cos(a * 0.8) * 0.45);
	at += gold == 1 ? vec3(0.15, 0.55 + 0.5 * pick, 0.1) * t : vec3(-0.55, -0.65 - 0.5 * pick, -0.2) * t;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 off = mod(at - cam, BOX) - BOX * 0.5;
	// Jamais collé à l'objectif, et pas de bord visible à la boîte.
	float size = (gold == 1 ? 0.045 : mix(0.05, 0.12, it.w)) * smoothstep(1.2, 3.5, length(off)) * (1.0 - smoothstep(9.5, 12.5, length(off.xz)));
	size *= step(pick, gold == 1 ? spark : ash);
	vec2 turn = vec2(cos(a), sin(a));
	vec2 q = gold == 1 ? VERTEX.xy : vec2(VERTEX.x * turn.x - VERTEX.y * turn.y, VERTEX.x * turn.y + VERTEX.y * turn.x) * vec2(1.0, 0.55 + 0.45 * abs(turn.y));
	POSITION = curved_position(cam + off + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	if (gold == 1) {
		ALBEDO = mix(vec3(1.0, 0.55, 0.16), vec3(1.0, 0.88, 0.45), 0.5 + 0.5 * sin(TIME * alive * 5.0 + pick * 40.0));
	} else {
		// Un sur vingt brûle encore.
		ALBEDO = pick * 20.0 < ash ? vec3(1.0, 0.42, 0.14) : mix(vec3(0.50, 0.47, 0.48), vec3(0.90, 0.86, 0.84), fract(pick * 9.0)) * day_tint.rgb;
	}
}
