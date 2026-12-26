// Dessin d'un poisson posé tel quel sur un plan : ni volume, ni ombrage, ni ombre reçue, seule la lumière du lieu compte.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
#include "res://shaders/skins.gdshaderinc"
#include "res://shaders/dither.gdshaderinc"

global uniform float ds_block;
uniform sampler2D art : source_color, filter_nearest, repeat_disable;
// Mutation, et gros pixels sur la longueur du poisson.
uniform int skin = 0;
uniform float skin_grain = 110.0;
// Avance vers la caméra, en mètres : le dessin passe devant la pique qui le traverse.
uniform float lift = 0.0;
// Le poisson d'un autre joueur : sa couleur, et la part de gros pixels qu'on en voit (0 : un vrai poisson).
uniform vec4 ghost : source_color = vec4(0.0);
// Le boss du volcan : sa propre lumière (dans le noir de sa grotte), et de combien il chauffe à blanc.
uniform float shine = 0.0;
uniform float heat = 0.0;
varying vec2 skin_at;

void vertex() {
	skin_at = VERTEX.xy;
	mat4 model = MODEL_MATRIX;
	if (ghost.a > 0.0) {
		// Un fantôme est vu de plusieurs caméras : il se tourne vers chacune.
		model = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(0.0, 0.0, 0.0, 1.0)) * mat4(MODEL_MATRIX[0], MODEL_MATRIX[1], MODEL_MATRIX[2], vec4(0.0, 0.0, 0.0, 1.0));
		model[3] = MODEL_MATRIX[3];
	}
	vec4 p = curved_position(VERTEX, model, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
	if (lift > 0.0) {
		vec4 near = p + PROJECTION_MATRIX * vec4(0.0, 0.0, lift, 0.0);
		p.z = near.z / near.w * p.w;
	}
	POSITION = p;
}

void fragment() {
	vec4 c = crisp(art, UV);
	if (c.a < 0.5 || (ghost.a > 0.0 && dither_at(ivec2(FRAGCOORD.xy / max(ds_block, 1.0))) >= ghost.a)) {
		discard;
	}
	ALBEDO = skin > 0 ? reskin(c.rgb, skin, skin_at * skin_grain, TIME) : c.rgb;
	ROUGHNESS = 1.0;
	// Les mutations gardent leur éclat la nuit.
	EMISSION = skin > 0 ? ALBEDO * 0.35 : ALBEDO * shine;
	if (heat > 0.0) {
		// Le clair s'embrase d'abord : le dessin reste lisible jusqu'au bout.
		float bright = dot(ALBEDO, vec3(0.3, 0.5, 0.2));
		vec3 hot = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.95, 0.72), smoothstep(0.1, 0.8, bright + heat * 0.5));
		ALBEDO = mix(ALBEDO, hot, heat);
		EMISSION = mix(EMISSION, hot, heat);
	}
	if (ghost.a > 0.0) {
		ALBEDO = mix(ALBEDO, ghost.rgb, 0.45);
		EMISSION = ALBEDO * 0.25;
	}
}

// Même lumière sur tout le dessin et sur ses deux faces, d'où qu'elle vienne. Dosée pour qu'à midi
// les couleurs soient celles du dessin.
void light() {
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * 0.72 / PI;
}
