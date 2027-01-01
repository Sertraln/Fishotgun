// Les gouttes que le sommet d'un geyser jette autour de lui (une instance = une goutte, en boucle) : une vraie cloche,
// étirée par sa vitesse. INSTANCE_CUSTOM.x = graine.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform float tall = 9.5;
uniform float force = 1.0;
varying float kind;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5);
}

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float turn = TIME / (1.0 + 0.7 * hash(seed + 1.0)) + seed * 13.0;
	float life = fract(turn);
	float go = floor(turn) + seed * 91.0;
	kind = hash(go + 4.0);
	float a = TAU * hash(go);
	float t = life * 1.55;
	vec3 speed = vec3(cos(a), 0.0, sin(a)) * mix(1.1, 3.4, hash(go + 1.0)) + vec3(0.0, mix(2.2, 6.4, hash(go + 2.0)) * force, 0.0);
	vec3 at = vec3(cos(a), 0.0, sin(a)) * 0.9 + vec3(0.0, tall, 0.0) + speed * t - vec3(0.0, 5.5 * t * t, 0.0);
	speed.y -= 11.0 * t;
	float size = mix(0.030, 0.095, kind * kind * kind) * smoothstep(0.0, 0.08, life) * (1.0 - 0.6 * life) * step(hash(go + 3.0), force) * step(0.0, at.y);
	vec3 way = (VIEW_MATRIX * vec4(speed, 0.0)).xyz;
	vec2 along = length(way.xy) > 0.01 ? normalize(way.xy) : vec2(0.0, 1.0);
	vec2 off = along * VERTEX.y * (1.0 + 0.16 * length(speed)) + vec2(-along.y, along.x) * VERTEX.x;
	vec3 wp = MODEL_MATRIX[3].xyz + at + (INV_VIEW_MATRIX[0].xyz * off.x + INV_VIEW_MATRIX[1].xyz * off.y) * size * 2.0;
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (dot(q, q) > 1.0) {
		discard;
	}
	// Une perle d'eau : le ciel s'y reflète en haut, son bord du bas est sombre.
	vec3 c = q.y > 0.35 ? vec3(0.235, 0.565, 0.730) : q.y > -0.05 ? vec3(0.42, 0.775, 0.87) : vec3(0.69, 0.925, 0.96);
	if (kind < 0.35 || length((q + vec2(0.28, 0.34)) * vec2(1.0, 0.8)) < 0.34) {
		c = vec3(0.97, 0.995, 1.0);
	}
	ALBEDO = c * day_tint.rgb;
}
