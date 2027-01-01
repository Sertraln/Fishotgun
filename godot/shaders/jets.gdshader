// Des filets d'eau lancés en l'air : chaque point suit sa vraie trajectoire, le filet s'étire, s'amincit, puis casse en
// gouttes. Au sommet d'un geyser, et autour du lapin qui s'y débat (scripts/geyser.gd). Une instance = un filet, en boucle ;
// INSTANCE_CUSTOM.x = graine. UV.y : 0 à la tête du filet, 1 à sa queue.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
// Hauteur d'où ils partent, plus ou moins « spread_y », et à quelle distance de l'axe.
uniform float tall = 9.5;
uniform float spread_y = 0.0;
uniform float ring = 0.95;
// Vitesses, au moins et au plus, en mètres par seconde : vers le dehors, vers le haut, et en tournant.
uniform vec2 away = vec2(0.8, 2.6);
uniform vec2 up = vec2(2.6, 6.4);
uniform float spin = 0.0;
uniform float weight = 11.0;
// Durée d'un filet, sa longueur (en secondes de vol), ses largeurs.
uniform float period = 1.35;
uniform float trail = 0.30;
uniform vec2 widths = vec2(0.05, 0.13);
// De 0 à 1 : tous, ou de moins en moins.
uniform float force = 1.0;
varying float luck;
varying float torn;

const vec3 DEEP = vec3(0.235, 0.565, 0.730);
const vec3 MID = vec3(0.420, 0.775, 0.870);
const vec3 PALE = vec3(0.690, 0.925, 0.960);
const vec3 FOAM = vec3(0.970, 0.995, 1.000);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5);
}

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float turn = TIME / (period * (0.75 + 0.5 * hash(seed + 1.0))) + seed * 13.0;
	float life = fract(turn);
	float go = floor(turn) + seed * 91.0;
	luck = hash(go + 4.0);
	float a = TAU * hash(go);
	vec3 out_ = vec3(cos(a), 0.0, sin(a));
	vec3 speed = out_ * mix(away.x, away.y, hash(go + 1.0)) + vec3(-out_.z, 0.0, out_.x) * spin * (0.6 + 0.8 * hash(go + 6.0));
	speed.y = mix(up.x, up.y, luck * hash(go + 2.0)) * force;
	// La tête est partie depuis « head » ; la queue ne quitte pas l'eau avant que le filet se détache.
	float head = life * period;
	float t = max(max(0.0, head - UV.y * trail * (0.6 + 0.8 * luck)), head - 0.42 * period);
	vec3 at = out_ * ring + vec3(0.0, tall + spread_y * (hash(go + 7.0) - 0.5), 0.0) + speed * t - vec3(0.0, 0.5 * weight * t * t, 0.0);
	vec3 way = speed - vec3(0.0, weight * t, 0.0);
	// Un ventre à la tête, une queue fine ; en vieillissant, des étranglements le coupent en perles.
	float slim = sqrt(clamp(UV.y * 9.0 + 0.12, 0.0, 1.0)) * mix(1.0, 0.25, UV.y) * smoothstep(1.0, 0.86, UV.y);
	torn = smoothstep(0.30, 0.85, life);
	slim *= 1.0 - torn * (0.5 + 0.5 * sin(UV.y * 19.0 + go * 5.0));
	float size = mix(widths.x, widths.y, luck * luck) * smoothstep(0.0, 0.10, life) * (1.0 - smoothstep(0.82, 1.0, life)) * step(hash(go + 3.0), force);
	vec3 wp = MODEL_MATRIX[3].xyz + at;
	vec3 side = cross(way, INV_VIEW_MATRIX[3].xyz - wp);
	side = length(side) > 0.001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	// Toujours du même côté de l'image : le reflet reste à gauche.
	side *= sign(dot(side, INV_VIEW_MATRIX[0].xyz) + 0.0001);
	wp += side * (UV.x - 0.5) * 2.0 * size * slim;
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	// De l'eau claire : un bord sombre d'un côté, un filet de lumière de l'autre, de l'écume à la tête.
	vec3 c = x > 0.52 ? DEEP : x > 0.05 ? MID : PALE;
	if ((x > -0.62 && x < -0.18) || UV.y < 0.10 + 0.10 * luck) {
		c = FOAM;
	}
	ALBEDO = mix(c, FOAM, 0.35 * torn * step(0.6, luck)) * day_tint.rgb;
}
