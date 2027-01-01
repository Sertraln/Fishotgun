// Une goutte de lave (scripts/boss/blast.gd, surge.gd) : trois aplats nets, clair au cœur, sombre au bord ; COLOR.r : sa
// chaleur, de 1 (jaune) à 0 (déjà une pierre).
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/tones.gdshaderinc"
varying float warm;

void vertex() {
	warm = COLOR.r;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float facing = dot(normalize(NORMAL), VIEW);
	vec3 core = mix(vec3(0.80, 0.28, 0.10), vec3(1.0, 0.95, 0.68), smoothstep(0.25, 0.8, warm));
	vec3 body = mix(vec3(0.34, 0.12, 0.12), vec3(1.0, 0.66, 0.20), smoothstep(0.2, 0.8, warm));
	vec3 edge = mix(vec3(0.17, 0.08, 0.11), vec3(0.85, 0.27, 0.10), smoothstep(0.1, 0.7, warm));
	ALBEDO = dye(facing > 0.80 ? core : facing > 0.42 ? body : edge);
}
