// La cire des bottes : épaisse et claire comme du miel, on voit le pied au travers. Des bulles prises dedans, des coulées qui
// glissent sans fin, un nid d'abeille gravé sur le revers, et des reflets francs.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_prepass_alpha;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
global uniform vec4 day_tint;
varying vec3 at;
varying vec3 way;
varying vec3 out_;

// Une coulée glisse le long de chaque colonne, à son heure.
float run(vec3 v, float time) {
	float lane = floor((atan(v.z, v.x) / TAU + 0.5) * 9.0);
	float luck = fract(sin(lane * 57.3) * 437.5);
	float head = 0.46 - fract(time * (0.10 + 0.07 * luck) + luck) * 0.85;
	float mid = abs(fract((atan(v.z, v.x) / TAU + 0.5) * 9.0) - 0.5);
	return smoothstep(0.42, 0.10, mid) * smoothstep(-0.05, 0.0, v.y - head) * smoothstep(0.24, 0.0, v.y - head) * step(-0.12, v.y);
}

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.022 * run(VERTEX, TIME);
	out_ = NORMAL;
	way = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz - VERTEX;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 v = normalize(way);
	vec3 n = normalize(out_) * (FRONT_FACING ? 1.0 : -1.0);
	float thin = 1.0 - abs(dot(n, v));
	float drip = run(at, TIME);
	// Épaisse au milieu, elle est plus sombre ; mince au bord, elle s'illumine. Le pied du modèle reste ambré.
	float deep = (1.0 - thin) * 0.62 + 0.30 * smoothstep(0.30, -0.20, at.y) - 0.22 * drip + 0.12 * (bruit(at * 9.0) - 0.5);
	vec3 col = deep > 0.70 ? vec3(0.80, 0.40, 0.07) : deep > 0.50 ? vec3(0.93, 0.55, 0.10) : deep > 0.28 ? vec3(1.0, 0.70, 0.17) : vec3(1.0, 0.86, 0.42);
	// Des bulles, un peu sous la surface : elles glissent quand on tourne autour.
	vec3 q = (at - v * 0.06) * 13.0 + vec3(0.0, -TIME * 0.10, 0.0);
	vec3 cell = floor(q);
	float luck = bruit_hash(cell);
	vec3 off = fract(q) - 0.5;
	float r = length(off) / (0.16 + 0.22 * fract(luck * 31.0));
	if (luck > 0.80 && r < 1.0) {
		col = r > 0.68 ? col * 0.80 : off.y > 0.03 ? vec3(1.0, 0.95, 0.70) : mix(col, vec3(1.0, 0.86, 0.46), 0.6);
	}
	// Le nid d'abeille du revers.
	if (at.y > 0.10 && at.y < 0.36 && FRONT_FACING) {
		vec2 h = vec2(atan(at.z, at.x) * 2.55, at.y * 15.0);
		vec2 s = vec2(1.0, 1.732);
		vec2 a = mod(h, s) - s * 0.5;
		vec2 b = mod(h - s * 0.5, s) - s * 0.5;
		vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
		float edge = max(g.x, dot(g, vec2(0.5, 0.866)));
		col = edge > 0.44 ? col * 0.80 : edge > 0.36 ? min(col * 1.10, vec3(1.0)) : col;
	}
	// Le reflet : une tache en haut à gauche de l'image, et un filet sur chaque coulée.
	vec3 seen = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float shine = dot(seen, normalize(vec3(-0.45, 0.55, 0.70)));
	if (FRONT_FACING && (shine > 0.955 || (drip > 0.55 && shine > 0.80))) {
		col = vec3(1.0, 0.98, 0.86);
	}
	ALBEDO = col * mix(vec3(1.0), day_tint.rgb, 0.8);
	ALPHA = FRONT_FACING ? clamp(0.66 + 0.30 * thin + 0.25 * drip, 0.0, 0.97) : 0.92;
}
