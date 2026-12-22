// Bulle en gros pixels, toujours face à la caméra. COLOR = teinte de l'instance.
// La taille vient de l'instance ; « mode » choisit ce qui la fait naître et éclater :
// 0 = le script ; 1 = route du Fishobus (INSTANCE_CUSTOM.x = mètre de la route) ; 2 = eau qui bout.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
uniform int mode = 0;
// Route : mètre atteint par le bus, longueur posée devant lui et gardée derrière.
uniform float reached = 0.0;
uniform float ahead = 13.0;
uniform float behind = 26.0;
varying vec4 tint;
varying float burst;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	float seed = INSTANCE_CUSTOM.y;
	tint = COLOR;
	burst = 0.0;
	if (mode == 1) {
		float lead = reached + ahead - INSTANCE_CUSTOM.x + 3.0 * seed;
		float born = clamp(lead / 4.0, 0.0, 1.0);
		// Elle gonfle, dépasse un peu sa taille, puis se pose.
		size *= born * (1.0 + 0.9 * (1.0 - born) * born * 4.0 * 0.5);
		at.y -= (1.0 - born) * 1.6;
		burst = clamp((lead - ahead - behind) / 5.0, 0.0, 1.0);
		at.y += 0.10 * sin(TIME * 2.4 + seed * 30.0) + burst * 1.8;
	} else if (mode == 2) {
		float turn = TIME * (0.3 + 0.35 * seed) + seed * 11.0;
		float age = fract(turn);
		float hop = floor(turn) + seed * 57.0;
		at.xz += (fract(sin(vec2(hop, hop + 2.3) * 12.99) * 437.5) - 0.5) * 7.0;
		size *= smoothstep(0.0, 0.8, age);
		at.y += size * 0.25;
		burst = smoothstep(0.84, 1.0, age);
	}
	size *= 1.0 + burst * 0.5;
	at += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(at, INV_VIEW_MATRIX), 1.0);
}

void fragment() {
	vec2 q = floor(UV * 12.0) - 5.5;
	float r = length(q);
	if (r > 6.0 || burst >= 1.0) {
		discard;
	}
	vec3 col = tint.rgb;
	float alpha = 0.42;
	if (r > 4.7) {
		// Bord plus soutenu en bas, clair en haut.
		col = q.y > 1.0 ? tint.rgb * 0.78 : mix(tint.rgb, vec3(1.0), 0.45);
		alpha = 0.95;
	} else if ((q.x < -1.0 && q.x > -4.0 && q.y < -2.0 && q.x + q.y < -4.5) || (abs(q.x - 2.5) < 0.6 && abs(q.y - 2.5) < 0.6)) {
		col = vec3(1.0);
		alpha = 0.95;
	}
	// En éclatant, il ne reste que des morceaux de l'anneau.
	if (burst > 0.0 && (r < 4.7 || fract(atan(q.y, q.x) * 1.273) < burst)) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha * tint.a;
}
