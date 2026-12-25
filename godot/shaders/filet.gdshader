// Filet d'eau de la fontaine : un tuyau dont l'eau court de UV.y = 0 à 1, plein au départ,
// et qui se défait en gouttes avant de toucher le bassin.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform float length_m = 1.0;

void vertex() {
	// Il gonfle et s'amincit au passage de l'eau.
	VERTEX += NORMAL * 0.014 * sin(UV.y * length_m * 9.0 - TIME * 13.0);
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float run = UV.y * length_m * 1.1 - TIME * 1.9;
	float lane = floor(UV.x * 5.0);
	float drop = fract(run + fract(sin(lane * 12.9) * 43.7));
	if (drop > 1.45 - UV.y * 0.95) {
		discard;
	}
	vec3 c = drop < 0.30 ? vec3(1.0) : drop < 0.62 ? vec3(0.78, 0.94, 1.0) : vec3(0.50, 0.78, 0.94);
	ALBEDO = c * mix(day_tint.rgb, vec3(1.0), 0.15);
}
