// Le venin de la lanterne : il éclaire tout seul, des bulles y montent, et sa surface balance.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
// Hauteurs du fond et de la surface.
uniform float low = -0.36;
uniform float high = 0.055;
varying vec3 at;
varying float top;

void vertex() {
	at = VERTEX;
	top = step(high - 0.002, VERTEX.y);
	VERTEX.y += top * (0.020 * sin(TIME * 2.1 + VERTEX.x * 8.0) + 0.012 * sin(TIME * 3.7 - VERTEX.z * 11.0));
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float up = clamp((at.y - low) / (high - low), 0.0, 1.0);
	vec2 q = vec2(atan(at.z, at.x) * 6.0, at.y * 34.0);
	float slow = bruit(vec3(q.x * 0.55, q.y * 0.13 - TIME * 0.5, TIME * 0.35));
	float heat = up * 0.75 + slow * 0.55 + 0.05 * sin(TIME * 4.0);
	vec3 col = heat < 0.42 ? vec3(0.13, 0.42, 0.20) : heat < 0.68 ? vec3(0.27, 0.68, 0.22) : heat < 0.95 ? vec3(0.52, 0.90, 0.28) : vec3(0.80, 1.0, 0.48);
	// Les bulles, chacune dans sa colonne.
	float lane = floor(q.x * 0.9);
	float luck = bruit_hash(vec3(lane, 3.0, 1.0));
	float rise = fract(TIME * (0.18 + 0.22 * luck) + luck * 7.0);
	vec2 b = vec2(fract(q.x * 0.9) - 0.5 - 0.15 * sin(TIME * 3.0 + luck * 9.0), (up - rise) * 9.0);
	float r = length(b) / (0.16 + 0.16 * luck);
	if (r < 1.0) {
		col = r > 0.62 ? vec3(0.86, 1.0, 0.55) : length(b + vec2(0.05, -0.05)) < 0.07 ? vec3(1.0) : vec3(0.42, 0.82, 0.30);
	}
	if (top > 0.5) {
		// La surface, et l'anneau que fait chaque goutte.
		float ring = abs(length(at.xz) - fract(TIME / 1.4) * 0.22);
		col = ring < 0.012 ? vec3(0.95, 1.0, 0.72) : vec3(0.74, 1.0, 0.42);
	}
	ALBEDO = col;
}
