// La fenêtre du Bureau, le soir : la pièce éclairée, le Don qui passe derrière les rideaux.
// Tout est dessiné sur le carreau : rien ne peut dépasser du cadre.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
// tools/bake_ombre.gd : à gauche de profil (vers la droite), à droite de face.
uniform sampler2D don : filter_nearest, repeat_disable;
// Où il est (-1,5 à 1,5), de quel côté il va, de face ou non, et sa hauteur de pas.
uniform float at = 9.0;
uniform float way = 1.0;
uniform bool front = false;
uniform float bob = 0.0;
const float GRID = 72.0;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

float box(vec2 p, vec2 c, vec2 h) { return step(max(abs(p.x - c.x) - h.x, abs(p.y - c.y) - h.y), 0.0); }

void fragment() {
	// De -1 à 1, vers le haut, en gros pixels.
	vec2 p = ((floor(UV * GRID) + 0.5) / GRID * 2.0 - 1.0) * vec2(1.0, -1.0);
	if (length(p) > 1.0) { discard; }
	// Le mur du fond, plus clair sous la suspension.
	float glow = floor(clamp(1.25 - length((p - vec2(0.12, 0.45)) * vec2(0.8, 1.0)), 0.0, 1.0) * 7.0) / 7.0;
	vec3 c = mix(vec3(0.84, 0.47, 0.20), vec3(1.0, 0.86, 0.50), glow);
	c *= mod(floor(p.x * 9.0), 2.0) < 1.0 ? 1.0 : 0.965;
	// Une étagère à dossiers, et le cadre d'un poisson.
	vec3 wood = vec3(0.55, 0.27, 0.15);
	if (box(p, vec2(-0.55, -0.12), vec2(0.27, 0.44)) > 0.5) {
		vec2 q = p - vec2(-0.82, -0.56);
		float row = mod(q.y, 0.29);
		float tall = 0.17 + 0.07 * fract(sin(floor(q.x / 0.055) * 7.7 + floor(q.y / 0.29) * 3.1) * 43.7);
		vec3 file = mix(vec3(0.62, 0.24, 0.24), vec3(0.45, 0.28, 0.55), fract(sin(floor(q.x / 0.055) * 3.3) * 17.0));
		c = row < 0.035 ? wood : row < tall ? file : vec3(0.44, 0.21, 0.14);
	}
	if (box(p, vec2(0.52, 0.16), vec2(0.22, 0.16)) > 0.5) {
		c = box(p, vec2(0.52, 0.16), vec2(0.17, 0.11)) > 0.5 ? vec3(0.98, 0.80, 0.52) : wood;
		vec2 f = p - vec2(0.50, 0.16);
		if (length(f * vec2(1.0, 1.9)) < 0.10 || (f.x > 0.08 && f.x < 0.14 && abs(f.y) < f.x - 0.06)) { c = wood; }
	}
	// La suspension.
	if (abs(p.x - 0.12) < 0.02 && p.y > 0.72) { c = wood; }
	if (p.y > 0.60 && p.y < 0.74 && abs(p.x - 0.12) < 0.16 - (p.y - 0.60) * 0.7) { c = vec3(0.40, 0.17, 0.33); }
	if (length((p - vec2(0.12, 0.59)) * vec2(1.0, 1.6)) < 0.07) { c = vec3(1.0, 0.98, 0.82); }
	// Lui, à contre-jour : on devine à peine ses couleurs.
	vec2 q = vec2((p.x - at) * way, p.y + 0.16 - bob) / 1.42 + 0.5;
	if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
		vec4 body = textureLod(don, vec2((q.x + (front ? 1.0 : 0.0)) * 0.5, 1.0 - q.y), 0.0);
		if (body.a > 0.5) { c = vec3(0.150, 0.075, 0.175) + body.rgb * vec3(0.52, 0.36, 0.34); }
	}
	// Le bas de la fenêtre, puis les rideaux retenus de chaque côté, devant tout le reste.
	if (p.y < -0.78) { c = wood * 0.8; }
	float open = 0.60 + 0.20 * smoothstep(0.55, -0.25, p.y) - 0.10 * smoothstep(-0.25, -0.9, p.y);
	if (abs(p.x) > open) {
		float fold = sin(abs(p.x) * 34.0 + p.y * 2.0);
		c = fold > 0.35 ? vec3(0.47, 0.22, 0.56) : fold > -0.5 ? vec3(0.36, 0.15, 0.45) : vec3(0.26, 0.10, 0.34);
		if (abs(p.y + 0.27) < 0.045) { c = vec3(1.0, 0.75, 0.37); }
	}
	if (p.y > 0.80 - 0.05 * abs(sin(p.x * 9.0))) { c = vec3(0.36, 0.15, 0.45); }
	ALBEDO = c;
}
