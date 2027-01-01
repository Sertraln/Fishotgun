// Matériau des objets du décor et des personnages : deux tons, lumière et ombre, séparés par
// un bord net (au lieu d'un éclairage réaliste), et courbure du monde en rouleau.
// Les matériaux importés des .glb sont convertis automatiquement (scripts/toon.gd).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/flutter.gdshaderinc"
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
// Ce qui luit tout seul, même la nuit (les parties lumineuses des armes).
uniform float lit = 0.0;
// Même réglage pour les lampes (feu de camp, lucioles, casino), dont le bord reste doux.
const float LAMP_SHADE = 0.55;
// Inclinaison à partir de laquelle une face passe à l'ombre du soleil.
const float SUN_EDGE = 0.16;

// Peau spéciale (mutation d'un poisson, arme au niveau 7), et gros pixels par unité du modèle.
uniform int skin = 0;
uniform float skin_grain = 26.0;
varying vec3 skin_at;

// Roche : plaques de la mosaïque du sol, posées sur chaque face (même dessin que le volcan).
uniform bool stone = false;
// Contraste des plaques : 1 pour la roche, presque rien pour la neige.
uniform float stone_depth = 1.0;
uniform sampler2D stone_mosaic : filter_nearest, repeat_enable;
varying vec3 stone_at;
// Bois : des veines dans le sens le plus long de la pièce.
uniform bool wood = false;
varying vec3 wood_at;

// Neige posée sur ce qui regarde le ciel (0 : aucune ; plus c'est haut, plus elle s'étale).
uniform float snow = 0.0;
// À cette hauteur, la pointe d'un sapin est toute blanche.
uniform float snow_tip = 1000.0;

vec3 wood_color(vec3 col, vec3 p) {
	p = floor(p * 24.0) / 24.0;
	float vein = sin((p.y + p.z * 0.8) * 27.0 + 1.3 * sin(p.x * 1.9 + p.z * 4.0) + 0.6 * sin(p.x * 5.3));
	float slow = sin((p.y - p.z) * 5.0 + p.x * 0.7);
	return col * (vein > 0.8 ? 0.80 : vein < -0.86 ? 1.10 : 1.0) * (1.0 + 0.05 * floor(slow * 2.0));
}

vec3 stone_color(vec3 col, vec3 p) {
	vec3 side = abs(cross(dFdx(p), dFdy(p)));
	bool top = side.y > max(side.x, side.z) * 1.6;
	vec2 at = top ? p.xz : (side.x > side.z ? p.zy : p.xy) * vec2(1.0, 0.6);
	vec4 m = texelFetch(stone_mosaic, ivec2(mod(floor(at / 5.0 * 128.0), 128.0)), 0);
	float edge = m.r * 12.75;
	float luck = fract(m.g * 11.7);
	// Teintes tirées par plaque, du froid au chaud, joint sombre et arête claire.
	vec3 tint = mix(vec3(0.90, 0.89, 0.96), vec3(1.10, 1.05, 1.01), floor(luck * 5.0) / 4.0);
	tint *= edge < 0.7 ? 0.78 : edge < 1.6 && fract(luck * 7.3) < 0.45 ? 1.09 : 1.0;
	return col * mix(vec3(1.0), tint, stone_depth);
}

// Sapins : ils s'effacent en trame quand ils passent entre la caméra et le lapin.
uniform bool see_through = false;
#include "res://shaders/voile.gdshaderinc"
// Les plantes des champs : elles s'écartent devant lui.
uniform bool yields = false;

// Stalactites : toute la pièce disparaît quand elle passe entre la caméra et un lapin.
uniform bool shy = false;
// Étais : quand la caméra est à moins de tant de mètres, ou regarde le lapin par-dessus la poutre.
uniform float shy_near = 0.0;

// Buissons : le haut du feuillage se balance doucement.
uniform bool breeze = false;

void vertex() {
	if (flutter > 0.0) {
		VERTEX = fluttered(VERTEX, COLOR.a, TIME);
	}
	skin_at = VERTEX;
	stone_at = mat3(MODEL_MATRIX) * VERTEX;
	if (wood) {
		vec3 big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		// Chaque pièce commence ailleurs dans le bois : deux planches n'ont pas les mêmes veines.
		wood_at = (big.y >= max(big.x, big.z) ? (VERTEX * big).yxz : big.x >= big.z ? VERTEX * big : (VERTEX * big).zyx) + fract(MODEL_MATRIX[3].xyz * 0.37) * 9.0;
	}
	UV = UV * uv_scale.xy + uv_offset.xy;
	if (breeze) {
		VERTEX.x += 0.024 * sin(TIME * 1.63 + MODEL_MATRIX[3].x * 0.63 + VERTEX.y * 0.47) * max(VERTEX.y - 0.12, 0.0);
	}
	if (yields) {
		VERTEX = parted(VERTEX, MODEL_MATRIX, TIME);
	}
	if (shy) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		float size = length(MODEL_MATRIX[1].xyz);
		if (distance(eye.xz, root.xz) < shy_near) {
			VERTEX = vec3(0.0);
		}
		for (int i = 0; i < 4; i++) {
			vec3 way = player_focus[i].xyz - eye;
			float t = dot(root.xz - eye.xz, way.xz) / max(dot(way.xz, way.xz), 0.001);
			if (shy_near > 0.0) {
				// Là où le regard passe dans son cadre : contre un montant, ou par-dessus la poutre.
				vec2 across = normalize(MODEL_MATRIX[0].xz);
				float ahead = dot(way.xz, vec2(-across.y, across.x));
				float cross_at = dot(root.xz - eye.xz, vec2(-across.y, across.x)) / (abs(ahead) > 0.01 ? ahead : 0.01);
				vec3 gate = eye + way * cross_at - root;
				float aside = abs(dot(gate.xz, across));
				if (dot(way, way) < 220.0 && cross_at > 0.0 && cross_at < 0.95 && aside < 3.1 * size && (aside > 1.45 * size || gate.y > 2.25 * size)) {
					VERTEX = vec3(0.0);
				}
				continue;
			}
			// Trop loin de cette caméra : le lapin d'un autre.
			if (dot(way, way) < 220.0 && t > -0.15 && t < 0.9 && distance(eye.xz + way.xz * t, root.xz) < 0.75 * size + 0.45 && abs(eye.y + way.y * t - root.y) < 2.6 * size + 0.4) {
				VERTEX = vec3(0.0);
			}
		}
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
	if (stone) {
		c.rgb = stone_color(c.rgb, stone_at);
	}
	if (wood) {
		c.rgb = wood_color(c.rgb, wood_at);
	}
	if (snow > 0.0) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		vec3 lump = floor(stone_at * 7.0);
		up += 0.3 * (fract(sin(dot(lump, vec3(12.9, 78.2, 37.7))) * 43758.5) - 0.5);
		up += 0.8 * smoothstep(0.72, 0.94, stone_at.y / snow_tip);
		c.rgb = up > 1.0 - snow ? vec3(0.93, 0.96, 1.0) : c.rgb * vec3(0.82, 0.90, 1.0);
	}
	if (see_through && !IN_SHADOW_PASS) {
		if (veiled(VERTEX, VIEW_MATRIX, FRAGCOORD.xy)) {
			discard;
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
	EMISSION = ALBEDO * (skin > 0 ? 0.35 : lit);
	// Une arme pas encore à nous : une ombre, que rien n'éclaire (Weapons.SHADOW).
	if (skin == 10) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0);
	}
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
