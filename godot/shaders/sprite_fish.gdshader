// Dessin d'un poisson posé tel quel sur un plan : ni volume, ni ombrage, ni ombre reçue, seule la lumière du lieu compte.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
#include "res://shaders/skins.gdshaderinc"
#include "res://shaders/dither.gdshaderinc"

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
// Poissons du volcan : la part de leur croûte de pierre encore en place, de 0 (nu) à 1.
uniform float crust = 0.0;
// La même croûte pour un autre boss : glace, laque, braise ou fer.
#include "res://shaders/tones.gdshaderinc"
varying vec2 skin_at;

// Des plaques de basalte : distance au joint le plus proche, puis le numéro de la plaque.
vec2 plates(vec2 p) {
	vec2 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 c = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
		float luck = skin_hash(c);
		float d = distance(p, c + 0.5 + 0.42 * (vec2(luck, fract(luck * 71.0)) * 2.0 - 1.0));
		if (d < first) {
			second = first;
			first = d;
			id = luck;
		} else {
			second = min(second, d);
		}
	}
	return vec2(second - first, id);
}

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
	vec2 plate = vec2(0.0);
	bool stone = false;
	if (crust > 0.0) {
		// Elle dépasse un peu du poisson : il est plus gros dedans.
		vec2 px = 2.2 / vec2(textureSize(art, 0));
		float near = max(max(texture(art, UV + vec2(px.x, 0.0)).a, texture(art, UV - vec2(px.x, 0.0)).a), max(texture(art, UV + vec2(0.0, px.y)).a, texture(art, UV - vec2(0.0, px.y)).a));
		plate = plates(skin_at * vec2(10.0, 12.0));
		stone = plate.y < 0.16 + 0.78 * crust && max(near, c.a) >= 0.5;
		c.a = stone ? 1.0 : c.a;
	}
	if (c.a < 0.5 || (ghost.a > 0.0 && dither_at(ivec2(FRAGCOORD.xy)) >= ghost.a)) {
		discard;
	}
	ALBEDO = skin > 0 ? reskin(c.rgb, skin, skin_at * skin_grain, TIME) : c.rgb;
	if (stone) {
		// Le dessin se devine dessous ; les joints rougeoient, de plus en plus à mesure qu'elle cède.
		vec3 rock = mix(vec3(0.270, 0.235, 0.265), vec3(0.480, 0.430, 0.440), fract(plate.y * 13.0));
		rock *= 0.82 + 0.36 * step(0.0, skin_at.y * 3.0 + 0.4 * sin(plate.y * 50.0));
		rock = mix(rock, ALBEDO * 0.55, 0.22);
		ALBEDO = plate.x < 0.10 ? mix(vec3(0.13, 0.09, 0.11), vec3(1.0, 0.45, 0.12), step(0.5, fract(plate.y * 7.0 + TIME * 0.4)) * (1.0 - 0.75 * crust)) : plate.x < 0.20 ? rock * 1.35 : rock;
		if (dyed) {
			// Le dessin reste lisible au travers.
			float bevel = plate.x < 0.10 ? 0.0 : plate.x < 0.22 ? 1.0 : 0.35 + 0.3 * fract(plate.y * 13.0);
			ALBEDO = mix(c.rgb, bevel < 0.5 ? mix(dye_low, dye_mid, bevel * 2.0) : mix(dye_mid, dye_high, bevel * 2.0 - 1.0), c.a < 0.5 || plate.x < 0.22 ? 0.9 : 0.62);
		}
	}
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
