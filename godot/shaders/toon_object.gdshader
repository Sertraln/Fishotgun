// Matériau des objets du décor et des personnages : ombrage doux à deux tons
// (au lieu d'un éclairage réaliste) et courbure du monde en rouleau.
// Les matériaux importés des .glb sont convertis automatiquement (scripts/toon.gd).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_col : source_color = vec4(1.0);
uniform bool use_tex = false;
uniform bool use_vertex_color = false;
uniform float alpha_cut = 0.0;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
// Luminosité de la face à l'ombre (0 = noir, 1 = aucune ombre).
uniform float shade = 0.55;
// Textures des personnages : gardées à leur taille d'origine même en rendu DS.
uniform bool ds_keep = false;

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 c = albedo_col;
	if (use_tex) {
		c *= ds_keep ? texture(albedo_tex, UV) : ds_texture(albedo_tex, UV);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	float edge = 1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	ALBEDO = c.rgb * (.93-.13*smoothstep(.55,1.,edge));
	if (c.a < alpha_cut) { discard; }
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = mix(shade, 1.0, smoothstep(-0.05, 0.12, ndl));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band / PI;
}
