// Une lueur ronde, additive, autour d'un objet qui éclaire : en paliers, comme le reste du dessin.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/panneau.gdshaderinc"
#include "res://shaders/battement.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float strength = 0.5;
uniform float grain = 40.0;
// Il palpite avec le cœur de lave.
uniform float pulse = 0.0;
// Repoussée derrière l'objet, de cette part de sa taille : elle l'entoure sans le voiler.
uniform float back = 0.0;
varying float glow;

void vertex() {
	glow = strength * (0.92 + 0.06 * sin(TIME * 5.3) + 0.05 * sin(TIME * 11.7)) * (1.0 + pulse * beat(TIME));
	vec3 wp = panneau(VERTEX.xy, MODEL_MATRIX, INV_VIEW_MATRIX, false, false);
	vec3 away = wp - INV_VIEW_MATRIX[3].xyz;
	wp += normalize(mix(away, -INV_VIEW_MATRIX[2].xyz, step(0.5, PROJECTION_MATRIX[3][3]))) * back * length(MODEL_MATRIX[0].xyz);
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 q = (floor(UV * grain) + 0.5) / grain - 0.5;
	float k = pow(max(0.0, 1.0 - length(q) * 2.0), 1.6);
	ALBEDO = tint.rgb * floor(k * 9.0) / 9.0 * glow;
	// Additive sans toucher à la transparence : en blend_add, elle faisait un carré noir dans les vignettes.
	ALPHA = 0.0;
}
