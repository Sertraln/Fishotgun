// L'eau d'un geyser (scripts/geyser.gd) : la colonne qui monte, le bouillon d'écume du sommet, puis la nappe qui s'ouvre,
// se troue et retombe en dentelle. Toute la forme est faite ici, d'après UV : x = tour (0 à 1), y = 0 au pied, 1 sous le champignon, 2 au bout des doigts.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform float tall = 9.5;
// Force du jet, de 0 à 1 : plus faible, les doigts se raccourcissent et se déchirent.
uniform float force = 1.0;
varying float drop;
varying float side;

const vec3 DEEP = vec3(0.235, 0.565, 0.730);
const vec3 MID = vec3(0.420, 0.775, 0.870);
const vec3 PALE = vec3(0.690, 0.925, 0.960);
const vec3 FOAM = vec3(0.970, 0.995, 1.000);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5);
}

void vertex() {
	float a = UV.x * TAU;
	float r;
	float y;
	if (UV.y <= 1.0) {
		float t = UV.y;
		// Des renflements montent le long de la colonne.
		r = 0.74 + 0.55 * pow(1.0 - t, 4.0) + 0.30 * pow(t, 6.0) + 0.07 * sin(t * tall * 1.5 - TIME * 13.0 + a) + 0.04 * sin(a * 4.0 + t * 7.0 - TIME * 3.0);
		y = t * (tall - 0.1);
		drop = -1.0;
	} else {
		float c = UV.y - 1.0;
		float lobes = 0.13 * sin(a * 5.0 + TIME * 1.7) + 0.07 * sin(a * 8.0 - TIME * 2.9);
		if (c < 0.4) {
			// Le dessus : un bouillon ; des vagues partent du milieu et roulent vers le bord.
			float t = c / 0.4;
			r = 1.35 * t * (1.0 + lobes * t);
			y = tall + 0.30 * (1.0 - t * t) + (0.05 + 0.12 * t) * sin(t * 11.0 - TIME * 9.0 + 1.4 * sin(a * 3.0 + TIME)) + 0.10 * t * sin(a * 5.0 - TIME * 4.0);
			drop = 0.0;
		} else {
			// Puis l'eau s'écarte et retombe, comme un parapluie.
			float t = (c - 0.4) / 0.6;
			r = (1.35 + 1.35 * t * (0.6 + 0.4 * force)) * (1.0 + lobes);
			y = tall + 0.30 * sin(min(t * 4.0, PI)) - 3.1 * t * t;
			drop = t;
		}
	}
	VERTEX = vec3(cos(a) * r, y, sin(a) * r);
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
	// De quel côté de l'écran regarde cette eau : la lumière vient toujours de la gauche.
	side = dot(normalize(vec3(cos(a), 0.0, sin(a))), INV_VIEW_MATRIX[0].xyz);
}

// Des traînées effilées qui courent avec l'eau : « flow » en mètres depuis le pied, dans l'autre sens une fois retombée.
float streak(float around, float flow, float lanes, float speed, float some) {
	float lane = floor(around * lanes);
	float id = hash(lane + lanes);
	float run = fract(flow * 0.17 - TIME * speed * (0.8 + 0.4 * hash(lane + 9.0)) + id * 7.0);
	float wide = 0.47 * smoothstep(0.0, 0.22, run) * (1.0 - smoothstep(0.35, 1.0, run));
	return step(some, hash(lane * 3.7 + lanes)) * step(abs(fract(around * lanes) - 0.5), wide);
}

// L'écume : des cellules d'eau claire, cernées de bulles blanches, emportées par le courant. « around » fait un tour en
// « lanes » cellules. Rend 0 sur le joint, 1 au milieu de la bulle.
float foam(float around, float down, float lanes) {
	vec2 p = vec2(around * lanes, down);
	vec2 cell = floor(p);
	float one = 9.0;
	float two = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(y));
			float id = mod(at.x, lanes) * 7.0 + at.y * 131.0;
			float d = distance(p, at + 0.5 + 0.42 * sin(vec2(hash(id), hash(id + 3.0)) * TAU + TIME * 1.3));
			two = min(two, max(one, d));
			one = min(one, d);
		}
	}
	// Des bulles rondes plutôt que des éclats : le joint s'arrondit dans les coins.
	return clamp(mix(two - one, 1.0 - 1.45 * one, 0.65), 0.0, 1.0);
}

void fragment() {
	float flow = UV.y <= 1.0 ? UV.y * tall : tall + max(drop, 0.0) * 4.0;
	float light = side + 0.22 * sin(flow * 1.9 - TIME * 9.0);
	vec3 col = light < -0.45 ? PALE : light < 0.40 ? MID : DEEP;
	if (streak(UV.x, flow, 13.0, 1.15, 0.30) > 0.0) {
		col = light < 0.55 ? PALE : MID;
	}
	if (streak(UV.x + 0.03, flow, 17.0, 1.45, 0.45) > 0.0) {
		col = FOAM;
	}
	if (UV.y > 1.0) {
		if (drop <= 0.0) {
			// Le dessus : blanc où l'eau jaillit, puis l'écume s'étire et laisse voir l'eau.
			float t = (UV.y - 1.0) / 0.4;
			float joint = foam(UV.x, t * 3.2 - TIME * 2.2, 11.0);
			float wave = sin(t * 11.0 - TIME * 9.0 + 1.4 * sin(UV.x * TAU * 3.0 + TIME));
			col = joint < 0.34 - 0.22 * t ? FOAM : joint < 0.54 - 0.16 * t || wave > 0.70 ? PALE : t > 0.45 && wave < -0.5 ? DEEP : MID;
			col = t < 0.22 || t > 0.95 ? FOAM : col;
		} else {
			// Des doigts de longueurs inégales, au bout rond, qui glissent et se referment.
			float lanes = 15.0;
			float slide = UV.x * lanes + 0.18 * sin(TIME * 2.3 + UV.x * 25.0);
			float lane = floor(slide);
			float x = fract(slide) - 0.5;
			float beat = floor(TIME * 1.6 + hash(mod(lane, lanes) + 3.0) * 5.0);
			float grown = fract(TIME * 1.6 + hash(mod(lane, lanes) + 3.0) * 5.0);
			float reach = (0.34 + 0.62 * hash(mod(lane, lanes) + beat * 17.0)) * mix(0.45, 1.0, sqrt(grown)) * mix(0.35, 1.0, force);
			reach -= x * x * (0.55 + reach);
			if (drop > reach) {
				discard;
			}
			// La nappe s'amincit : elle se troue au milieu de ses cellules, il ne reste que la dentelle des joints.
			float joint = foam(UV.x, drop * 4.6 - TIME * 3.4, 19.0);
			float thin = mix(1.25, 0.20, smoothstep(0.12, 0.80, drop));
			if (joint > thin || (drop > 0.30 && abs(x) > 0.5 - 0.30 * (drop - 0.30))) {
				discard;
			}
			col = joint < 0.09 || joint > thin - 0.05 ? FOAM : joint < 0.24 ? PALE : light < 0.1 ? MID : DEEP;
			col = drop > reach - 0.08 || drop < 0.08 ? FOAM : col;
		}
	} else if (UV.y > 0.94 || flow < 0.5 + 0.35 * sin(UV.x * 44.0 + TIME * 6.0)) {
		col = FOAM;
	}
	if (FRONT_FACING && UV.y > 1.4) {
		// L'intérieur du parapluie, à l'ombre.
		col *= vec3(0.70, 0.80, 0.90);
	}
	ALBEDO = col * day_tint.rgb;
}
