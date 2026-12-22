// Dessin d'un poisson posé tel quel sur un plan : ni volume, ni ombrage, ni ombre reçue, seule la lumière du lieu compte.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
#include "res://shaders/skins.gdshaderinc"

uniform sampler2D art : source_color, filter_nearest, repeat_disable;
// Mutation, et gros pixels sur la longueur du poisson.
uniform int skin = 0;
uniform float skin_grain = 110.0;
// Avance vers la caméra, en mètres : le dessin passe devant la pique qui le traverse.
uniform float lift = 0.0;
varying vec2 skin_at;

void vertex() {
	skin_at = VERTEX.xy;
	vec4 p = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
	if (lift > 0.0) {
		vec4 near = p + PROJECTION_MATRIX * vec4(0.0, 0.0, lift, 0.0);
		p.z = near.z / near.w * p.w;
	}
	POSITION = p;
}

void fragment() {
	vec4 c = crisp(art, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = skin > 0 ? reskin(c.rgb, skin, skin_at * skin_grain, TIME) : c.rgb;
	ROUGHNESS = 1.0;
	// Les mutations gardent leur éclat la nuit.
	EMISSION = skin > 0 ? ALBEDO * 0.35 : vec3(0.0);
}

// Même lumière sur tout le dessin et sur ses deux faces, d'où qu'elle vienne. Dosée pour qu'à midi
// les couleurs soient celles du dessin.
void light() {
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * 0.72 / PI;
}
