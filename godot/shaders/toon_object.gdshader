// Matériau des objets du décor et des personnages : deux tons, lumière et ombre, séparés par
// un bord net (au lieu d'un éclairage réaliste), et courbure du monde en rouleau.
// Les matériaux importés des .glb sont convertis automatiquement (scripts/toon.gd).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
#include "res://shaders/dither.gdshaderinc"
#include "res://shaders/skins.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo_col : source_color = vec4(1.0);
uniform bool use_tex = false;
uniform bool use_vertex_color = false;
uniform float alpha_cut = 0.0;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
// Part du soleil qui reste sur la face à l'ombre (0 = ombre la plus marquée, 1 = aucune ombre).
uniform float shade = 0.1;
// Faux : l'objet garde l'ombre de ses propres faces, mais rien ne le couvre (le marchand sous son toit).
uniform bool covered = true;
// Même réglage pour les lampes (feu de camp, lucioles, casino), dont le bord reste doux.
const float LAMP_SHADE = 0.55;
// Inclinaison à partir de laquelle une face passe à l'ombre du soleil.
const float SUN_EDGE = 0.16;

// Peau spéciale (mutation d'un poisson, arme au niveau 7), et gros pixels par unité du modèle.
uniform int skin = 0;
uniform float skin_grain = 26.0;
varying vec3 skin_at;

// Sapins : ils s'effacent en trame quand ils passent entre la caméra et le lapin.
uniform bool see_through = false;
global uniform vec3 player_focus;
global uniform float ds_block;

// Trame à la taille des gros pixels de l'écran.
float veil_pattern(vec2 pixel) {
	return dither_at(ivec2(pixel / max(ds_block, 1.0)));
}

// Buissons : le haut du feuillage se balance doucement.
uniform bool breeze = false;

void vertex() {
	skin_at = VERTEX;
	UV = UV * uv_scale.xy + uv_offset.xy;
	if (breeze) {
		VERTEX.x += 0.024 * sin(TIME * 1.63 + MODEL_MATRIX[3].x * 0.63 + VERTEX.y * 0.47) * max(VERTEX.y - 0.12, 0.0);
	}
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 c = albedo_col;
	if (use_tex) {
		c *= crisp(albedo_tex, UV);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	if (see_through && !IN_SHADOW_PASS) {
		vec3 rabbit = (VIEW_MATRIX * vec4(player_focus, 1.0)).xyz;
		float t = dot(VERTEX, rabbit) / dot(rabbit, rabbit);
		if (t > 0.0 && t < 0.95) {
			float solid = smoothstep(1.0, 2.1, length(VERTEX / t - rabbit));
			if (veil_pattern(FRAGCOORD.xy) > max(solid, 0.16)) {
				discard;
			}
		}
	}
	if (skin > 0) {
		c.rgb = reskin(c.rgb, skin, vec2(skin_at.x + skin_at.z, skin_at.y) * skin_grain, TIME);
	}
	float edge = 1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	ALBEDO = c.rgb * (.93-.13*smoothstep(.55,1.,edge));
	if (c.a < alpha_cut) { discard; }
	ROUGHNESS = 1.0;
	// Les peaux spéciales gardent leur éclat la nuit.
	EMISSION = skin > 0 ? ALBEDO * 0.35 : vec3(0.0);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = mix(LAMP_SHADE, 1.0, smoothstep(-0.05, 0.12, ndl)) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		// À l'ombre si la face tourne le dos au soleil, ou si un autre morceau du décor la couvre
		// (ATTENUATION : toit de la cabane sur ses murs, tête du lapin sur son corps).
		band = mix(shade, 1.0, step(SUN_EDGE, ndl) * (covered ? step(0.5, ATTENUATION) : 1.0));
	}
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band / PI;
}
