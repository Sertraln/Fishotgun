// Les plaques de basalte du cœur de lave : chacune se soulève avec le battement, de son côté (UV, UV2.x : sa direction ;
// UV2.y : sa graine). Leur dessous, chaud, garde sa couleur ; le reste prend l'ombre comme les autres objets.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/battement.gdshaderinc"
varying float hot;

void vertex() {
	vec3 way = vec3(UV.x, UV2.x, -UV.y);
	float seed = UV2.y;
	float lift = 0.050 * beat(TIME - 0.05 * seed) + 0.014 * sin(TIME * 1.7 + seed * 40.0) + 0.010;
	hot = smoothstep(0.75, 0.95, COLOR.r);
	VERTEX += way * lift;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float glow = smoothstep(0.35, 0.8, COLOR.r);
	ALBEDO = COLOR.rgb * (1.0 - glow);
	EMISSION = COLOR.rgb * glow * (1.0 + 0.35 * beat(TIME));
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(0.18, 1.0, step(0.16, ndl)) : mix(0.55, 1.0, smoothstep(-0.05, 0.12, ndl)) * ATTENUATION) / PI;
}
