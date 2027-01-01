// La fine glace des lacs de la Banquise, le temps d'une pêche (scripts/fishing/thin_ice.gd) : elle prend depuis le lapin,
// et chaque trou est vraiment un trou. Dessous, on ne devine presque plus les ombres.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://shaders/curve.gdshaderinc"

global uniform vec4 day_tint;
uniform vec3 heart;
uniform float reach = 0.0;
// x, z, rayon.
uniform vec3 holes[16];

varying vec3 world_pos;

vec2 luck(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 p = floor(world_pos.xz * 14.0) / 14.0;
	float edge = reach - distance(p, heart.xz) + 0.7 * sin(p.x * 1.7 + 1.3 * sin(p.y * 1.1)) + 0.4 * sin(p.y * 2.9);
	float rim = 99.0;
	for (int i = 0; i < 16; i++) {
		vec2 off = p - holes[i].xy;
		float a = atan(off.y, off.x);
		rim = min(rim, holes[i].z <= 0.0 ? 99.0 : length(off) - holes[i].z * (0.88 + 0.12 * sin(a * 5.0 + holes[i].x * 7.0) + 0.07 * sin(a * 11.0)));
	}
	if (edge < 0.0 || rim < 0.0) {
		discard;
	}
	// De grandes plaques, et leurs fêlures.
	vec2 q = p * 0.42;
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 c = floor(q) + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
		vec2 l = luck(c);
		float d = distance(q, c + l);
		if (d < first) {
			second = first;
			first = d;
			id = l.x;
		} else {
			second = min(second, d);
		}
	}
	bool crack = second - first < 0.035 * (1.0 + 3.0 * smoothstep(1.4, 0.0, rim));
	vec3 col = mix(vec3(0.62, 0.80, 0.90), vec3(0.76, 0.89, 0.95), step(0.5, id));
	col = mix(col, vec3(0.86, 0.95, 0.99), step(0.93, fract((p.x + p.y * 0.6) * 0.31 + id)));
	col = crack || rim < 0.16 || edge < 0.2 ? vec3(0.97, 1.0, 1.0) : rim < 0.34 ? vec3(0.45, 0.66, 0.80) : col;
	ALBEDO = col * day_tint.rgb;
	ALPHA = crack || rim < 0.16 ? 0.95 : 0.80;
}
