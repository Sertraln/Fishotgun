// Eau de Fishotgun : nappes bleu profond, éclats de lumière et écume, tous en polygones.
// Rien ne glisse d'un bloc : chaque polygone naît, suit le courant quelques secondes, puis rapetisse.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/curve.gdshaderinc"

global uniform vec4 day_tint;
global uniform float night_amount;

// Distance à la rive et courant (tools/bake_shore.gd), sur shore_span mètres centrés sur l'origine.
uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform float shore_span = 341.0;
// Trois carrés de polygones : nappes, éclats de lumière, écume.
uniform sampler2D mosaic : filter_nearest, repeat_enable;

uniform vec3 deep_col = vec3(0.050, 0.240, 0.460);
uniform vec3 mid_col = vec3(0.090, 0.385, 0.600);
uniform vec3 shallow_col = vec3(0.235, 0.610, 0.720);
uniform vec3 glint_col = vec3(0.560, 0.800, 0.900);
uniform vec3 foam_col = vec3(0.880, 0.955, 0.930);
// Vitesse du courant, en mètres par seconde.
uniform float current = 0.55;

const float TEXELS = 256.0;   // pixels d'un carré
const float DENSITY = 25.6;   // pixels par mètre, comme l'herbe et la terre
const float SHEETS = 0.0;
const float GLINTS = 1.0;
const float FOAM = 2.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

float shore_at(vec2 p) {
	return texture(shore_map, p / shore_span + 0.5).r * 12.0;
}

// Polygone sous le pixel : distance au bord (en pixels), tirage, décalage vers son centre (en mètres).
vec4 shape_at(float sheet, vec2 px) {
	vec4 m = texelFetch(mosaic, ivec2(mod(px, TEXELS) + vec2(sheet * TEXELS, 0.0)), 0);
	return vec4(m.r * 25.5, m.g, (m.ba * 255.0 - 128.0) / (2.0 * DENSITY));
}

// Une génération de polygones portée par le courant. Renvoie le polygone et sa croissance (0 à 1).
vec4 drifting(float sheet, vec2 p, vec2 flow, float period, float turn, out float life) {
	float age = fract(TIME / period + turn);
	life = 1.0 - abs(age * 2.0 - 1.0);
	vec2 shift = flow * current * period * (age - 0.5);
	return shape_at(sheet, floor((p - shift + turn * vec2(13.7, 7.9)) * DENSITY));
}

void fragment() {
	vec2 p = (floor(world_pos.xz * DENSITY) + 0.5) / DENSITY;
	vec4 here = texture(shore_map, p / shore_span + 0.5);
	float dist = here.r * 12.0;
	vec2 flow = (here.gb - 0.502) * 2.0;
	float far = smoothstep(30.0, 75.0, length(VERTEX));

	// Fond : de plus en plus sombre vers le large.
	float depth = smoothstep(2.0, 11.0, dist);
	vec3 col = mix(mid_col, deep_col, depth);

	// Grandes nappes à peine plus claires, deux générations qui se relaient.
	for (int i = 0; i < 2; i++) {
		float life;
		vec4 s = drifting(SHEETS, p, flow, 14.0, float(i) * 0.5, life);
		float luck = fract(s.y * 11.7);
		float gap = 22.0 * (1.0 - smoothstep(0.05, 0.55, life - luck * 0.25));
		if (s.x > gap + 0.05) {
			col = mix(col, mix(shallow_col, mid_col * 1.25, 0.6), 0.10 + 0.13 * fract(s.y * 5.3));
		}
	}

	// Hauts-fonds : des plaques claires serrées contre la rive, qui rapetissent vers le large.
	float sway = 0.35 * sin(TIME * 0.55 + p.x * 0.21 + p.y * 0.17);
	vec4 bed = shape_at(FOAM, floor((p * 0.5 + vec2(3.1, 5.7)) * DENSITY));
	float bed_shore = shore_at(p + bed.zw * 2.0) + (fract(bed.y * 7.7) - 0.5) * 1.6;
	col = mix(col, shallow_col, 0.75 * (1.0 - smoothstep(0.1, 3.4, dist)));
	if (bed.x > 0.05 + 13.0 * smoothstep(0.6, 4.6, bed_shore + sway)) {
		col = mix(col, shallow_col * (0.96 + 0.16 * fract(bed.y * 3.9)), 0.42);
	}

	// Éclats de lumière : fins, clairsemés, portés par le courant.
	float shine = 0.0;
	for (int i = 0; i < 3; i++) {
		float life;
		vec4 g = drifting(GLINTS, p, flow, 7.0, float(i) / 3.0, life);
		float luck = fract(g.y * 17.3);
		float gap = 6.0 * (1.0 - smoothstep(0.0, 0.55, life - luck * 0.25));
		// Par bancs : la lumière accroche certaines zones et en laisse d'autres calmes.
		vec2 c = p + g.zw;
		float patchy = sin(c.x * 0.31 + TIME * 0.11) + sin(c.y * 0.43 - c.x * 0.17) + sin(c.y * 0.19 + 2.0);
		if (g.x > gap + 0.05 && luck * 2.8 - 0.8 < patchy) {
			shine = max(shine, luck < 0.3 ? 0.85 : 0.38);
		}
	}
	col = mix(col, glint_col, shine * (1.0 - 0.6 * far) * smoothstep(0.5, 1.6, dist));

	// Écume : un liseré irrégulier qui respire, puis des morceaux détachés de plus en plus petits.
	float breath = 0.5 + 0.5 * sin(TIME * 1.1 + p.x * 0.47 - p.y * 0.39);
	vec4 f = shape_at(FOAM, floor((p * 1.5 + vec2(1.3, 0.4)) * DENSITY));
	float foam_shore = shore_at(p + f.zw / 1.5) + (fract(f.y * 9.1) - 0.5) * 0.6;
	float reach = 0.50 + 0.40 * breath;
	if (f.x > 0.05 + 9.0 * smoothstep(reach * 0.35, reach * 1.25, foam_shore) || dist < 0.13 + 0.09 * breath) {
		col = mix(col, foam_col, fract(f.y * 4.7) < 0.45 ? 0.62 : 0.86);
	}

	// La nuit, la lune garde les éclats lisibles sans éclairer toute l'eau.
	ALBEDO = col * day_tint.rgb + glint_col * shine * night_amount * 0.10 * day_tint.rgb;
}
