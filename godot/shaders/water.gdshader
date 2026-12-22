// Eau de Fishotgun : nappes bleu profond, éclats de lumière et écume, tous en polygones.
// Rien ne glisse d'un bloc : chaque polygone naît, suit le courant quelques secondes, puis rapetisse.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/curve.gdshaderinc"

global uniform vec4 day_tint;
global uniform float night_amount;

#include "res://shaders/water_shapes.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"

// Près du bord : distance signée à la rive (rouge, de -3 m à terre à +3 m) et pente de la plage (vert).
uniform sampler2D tide_map : filter_linear, repeat_disable;

uniform vec3 deep_col = vec3(0.050, 0.240, 0.460);
uniform vec3 mid_col = vec3(0.090, 0.385, 0.600);
uniform vec3 shallow_col = vec3(0.235, 0.610, 0.720);
uniform vec3 glint_col = vec3(0.560, 0.800, 0.900);
uniform vec3 foam_col = vec3(0.880, 0.955, 0.930);
// Eau chaude du volcan : des bulles crèvent la surface (0 = eau calme).
uniform float boil = 0.0;
// Pied de la cascade (x, z des deux bouts) : l'eau y mousse. Nul = pas de cascade.
uniform vec4 falls = vec4(0.0);

// Ronds de bulles : chacune gonfle, crève et laisse un anneau. Une par case, ailleurs à chaque fois.
float simmer(vec2 p) {
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = p / 1.7 + float(i) * 0.5;
		vec2 cell = floor(q);
		float luck = fract(sin(dot(cell, vec2(12.99, 78.23)) + float(i) * 4.7) * 437.58);
		float turn = TIME * (0.35 + 0.3 * luck) + luck * 9.0;
		float age = fract(turn);
		vec2 spot = 0.3 + 0.4 * fract(sin(vec2(luck, luck + 0.37) * (floor(turn) + 3.0) * 91.7) * 43.3);
		float reach = length(fract(q) - spot) * 1.7;
		float size = 0.10 + 0.34 * luck;
		if (age < 0.6) {
			float r = size * age / 0.6;
			ring = max(ring, reach < r ? (reach > r - 0.07 ? 0.9 : 0.35) : 0.0);
		} else if (abs(reach - size * (0.6 + age)) < 0.05) {
			ring = max(ring, 1.0 - (age - 0.6) / 0.4);
		}
	}
	return ring;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 lifted = VERTEX + vec3(0.0, swell_at(world_pos.xz), 0.0); // le plan d'eau n'est ni tourné ni agrandi
	POSITION = curved_position(lifted, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

// Distance au bord de l'eau du moment : la rive recule quand la houle monte.
float waterline(vec2 p, float swell) {
	vec2 uv = p / shore_span + 0.5;
	float dist = shore_at(p);
	vec2 beach = texture(tide_map, uv).rg;
	float close = beach.r * 6.0 - 3.0 + swell / max(beach.g, 0.05);
	return max(mix(close, dist, smoothstep(1.6, 2.6, dist)), 0.0);
}

void fragment() {
	vec2 p = (floor(world_pos.xz * DENSITY) + 0.5) / DENSITY;
	vec4 here = texture(shore_map, p / shore_span + 0.5);
	float swell = swell_at(p);
	float dist = waterline(p, swell);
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
	float bed_shore = waterline(p + bed.zw * 2.0, swell) + (fract(bed.y * 7.7) - 0.5) * 1.6;
	col = mix(col, shallow_col, 0.75 * (1.0 - smoothstep(0.1, 3.4, dist)));
	if (bed.x > 0.05 + 13.0 * smoothstep(0.6, 4.6, bed_shore + sway)) {
		col = mix(col, shallow_col * (0.96 + 0.16 * fract(bed.y * 3.9)), 0.42);
	}

	// Éclats de lumière : fins, clairsemés, portés par le courant.
	float shine = glints(p, flow);
	col = mix(col, glint_col, shine * (1.0 - 0.6 * far) * smoothstep(0.5, 1.6, dist));

	// Écume : un liseré irrégulier qui respire, puis des morceaux détachés de plus en plus petits.
	float breath = 0.5 + 0.5 * sin(TIME * 1.1 + p.x * 0.47 - p.y * 0.39);
	vec4 f = shape_at(FOAM, floor((p * 1.5 + vec2(1.3, 0.4)) * DENSITY));
	float foam_shore = waterline(p + f.zw / 1.5, swell) + (fract(f.y * 9.1) - 0.5) * 0.6;
	float reach = 0.50 + 0.40 * breath;
	if (f.x > 0.05 + 9.0 * smoothstep(reach * 0.35, reach * 1.25, foam_shore) || dist < 0.13 + 0.09 * breath) {
		col = mix(col, foam_col, fract(f.y * 4.7) < 0.45 ? 0.62 : 0.86);
	}

	if (boil > 0.0) {
		col = mix(col, foam_col, boil * simmer(p) * (1.0 - 0.7 * far));
	}
	if (falls != vec4(0.0)) {
		vec2 along = falls.zw - falls.xy;
		vec2 off = p - falls.xy - along * clamp(dot(p - falls.xy, along) / dot(along, along), 0.0, 1.0);
		vec4 churn = shape_at(FOAM, floor((p * 1.2 - normalize(off) * fract(TIME * 0.35) * 2.0) * DENSITY));
		float near = length(off) + (fract(churn.y * 9.1) - 0.5) * 2.0;
		if (churn.x > 0.05 + 9.0 * smoothstep(1.2, 6.5, near)) {
			col = mix(col, foam_col, 0.85 - 0.1 * near);
		}
	}

	// La nuit, la lune garde les éclats lisibles sans éclairer toute l'eau.
	ALBEDO = col * day_tint.rgb + glint_col * shine * night_amount * 0.10 * day_tint.rgb;
}
