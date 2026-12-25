// La petite fenêtre du temps qu'il fait (sky_badge.gd) : un soleil qui cligne des yeux, une lune qui dort,
// un nuage qui se gonfle quand il pleut. Tout est peint en gros pixels et ne s'arrête jamais de bouger.
shader_type canvas_item;
#include "res://shaders/dither.gdshaderinc"
/** Part de nuit et part d'averse, de 0 à 1. */
uniform float night = 0.0;
uniform float wet = 0.0;
uniform float grid = 46.0;
/** 0 : image fixe (mouvements réduits). */
uniform float alive = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

// Boules d'un nuage, en gros pixels autour de son centre ; négatif dedans.
float puff(vec2 p, float s) {
	float d = length(p) - 6.0 * s;
	d = min(d, length(p - vec2(-6.5, 1.8) * s) - 4.2 * s);
	d = min(d, length(p - vec2(6.8, 1.4) * s) - 4.6 * s);
	d = min(d, length(p - vec2(2.6, -2.6) * s) - 4.6 * s);
	return max(d, p.y - 4.6 * s);
}

vec4 cloud(vec2 p, float s, vec3 body, vec3 shade, vec3 ink) {
	float d = puff(p, s);
	if (d > 0.9) {
		return vec4(0.0);
	}
	return vec4(d > -0.2 ? ink : p.y > 1.6 * s || puff(p + vec2(1.2, 1.6), s) > -0.4 && p.y > 0.0 ? shade : body, 1.0);
}

void fragment() {
	float t = TIME * alive;
	vec2 cell = floor(UV * grid);
	vec2 p = cell + 0.5;
	vec2 edge = min(cell, grid - 1.0 - cell);
	if (edge.x + edge.y < 3.0) {
		discard;
	}
	float grain = dither_at(ivec2(cell)) - 0.5;
	float dusk = clamp(1.0 - abs(night - 0.4) / 0.4, 0.0, 1.0);
	// Le ciel, en cinq bandes tramées.
	float h = clamp(floor(p.y / grid * 6.0 + grain) / 5.0, 0.0, 1.0);
	vec3 day = mix(vec3(0.31, 0.65, 0.90), vec3(0.80, 0.94, 0.94), h);
	vec3 dark = mix(vec3(0.09, 0.10, 0.25), vec3(0.30, 0.31, 0.56), h);
	vec3 o = mix(day, dark, night);
	o = mix(o, mix(vec3(0.62, 0.45, 0.68), vec3(1.0, 0.66, 0.42), h), dusk * 0.85);
	o = mix(o, mix(vec3(0.38, 0.45, 0.56), vec3(0.62, 0.69, 0.75), h) * mix(1.0, 0.55, night), wet);
	// Les étoiles.
	vec2 lot = floor(cell / 6.0);
	vec2 star = lot * 6.0 + floor(vec2(hash(lot), hash(lot + 7.0)) * 5.0);
	float wink = 0.5 + 0.5 * sin(t * (1.2 + hash(lot + 3.0) * 1.8) + hash(lot) * 40.0);
	float far = abs(cell.x - star.x) + abs(cell.y - star.y);
	if (hash(lot + 11.0) > 0.45 && cell.y < 32.0 && (far < 0.5 || far < 1.5 && wink > 0.86)) {
		o = mix(o, vec3(1.0, 0.96, 0.78), night * (1.0 - wet) * wink);
	}
	// Le soleil se couche derrière la colline pendant que la lune se lève.
	float mid = grid * 0.5;
	vec2 s = p - vec2(mid, 18.0 + 0.9 * sin(t * 1.3) + smoothstep(0.0, 0.75, night) * 36.0);
	float r = length(s);
	float a = atan(s.y, s.x) + t * 0.28;
	float tooth = abs(fract(a / TAU * 9.0) - 0.5) * 2.0;
	float reach = 14.6 + 1.3 * sin(t * 2.1) - tooth * 5.4;
	if (r < reach && r > 9.0) {
		o = mix(vec3(1.0, 0.72, 0.22), o, step(12.6, r) * step(0.0, grain) * 0.4);
	}
	if (r < 9.6) {
		o = r > 8.6 ? vec3(0.80, 0.40, 0.12) : length(s + vec2(1.6, 2.0)) < 7.0 ? vec3(1.0, 0.88, 0.36) : vec3(1.0, 0.74, 0.24);
		if (length(s + vec2(3.4, 4.2)) < 1.7) {
			o = vec3(1.0, 0.98, 0.78);
		}
		// Son visage : il regarde à gauche, à droite, et cligne.
		vec2 f = floor(s - vec2(1.4 * sin(floor(t * 0.4) * 2.4), 0.0) + 0.5);
		bool shut = fract(t * 0.27) < 0.035;
		vec2 e = vec2(abs(f.x) - 3.0, f.y);
		if (e.x == 0.0 && (shut ? e.y == 0.0 : e.y >= -1.0 && e.y <= 1.0)) {
			o = vec3(0.32, 0.16, 0.12);
		}
		if (e.x >= 1.0 && e.x <= 2.0 && e.y == 2.0) {
			o = vec3(1.0, 0.56, 0.34);
		}
		if (f.y == 3.0 && abs(f.x) <= 1.0 || f.y == 2.0 && abs(f.x) == 2.0) {
			o = vec3(0.32, 0.16, 0.12);
		}
	}
	vec2 m = p - vec2(mid, 18.0 + 1.1 * sin(t * 0.9) + (1.0 - smoothstep(0.35, 1.0, night)) * 36.0);
	float lean = 0.10 * sin(t * 0.7);
	m = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * m;
	float full = length(m);
	float bite = length(m - vec2(6.2, -3.4));
	if (full < 11.0 && bite > 7.6) {
		o = full > 10.0 || bite < 8.6 ? vec3(0.44, 0.38, 0.58) : m.x + m.y < -3.0 ? vec3(1.0, 0.97, 0.80) : vec3(0.96, 0.87, 0.60);
		vec2 f = floor(m + 0.5);
		// Un œil fermé, une joue.
		if (f.y == 1.0 && f.x >= -5.0 && f.x <= -3.0 || f.y == 0.0 && (f.x == -6.0 || f.x == -2.0)) {
			o = vec3(0.34, 0.26, 0.42);
		}
		if (f.y == 3.0 && (f.x == -5.0 || f.x == -4.0)) {
			o = vec3(1.0, 0.68, 0.58);
		}
	}
	// Deux nuages passent devant, plus clairs le jour.
	vec3 cream = mix(vec3(1.0, 0.99, 0.95), vec3(0.45, 0.46, 0.70), night);
	vec3 cool = mix(vec3(0.80, 0.89, 0.94), vec3(0.31, 0.32, 0.54), night);
	vec3 rim = mix(vec3(0.52, 0.66, 0.76), vec3(0.18, 0.18, 0.34), night);
	vec4 c = cloud(p - vec2(mod(t * 1.7 + 8.0, grid + 26.0) - 13.0, 29.0 + 0.6 * sin(t * 1.1)), 0.62, cream, cool, rim);
	o = mix(o, c.rgb, c.a * (1.0 - wet));
	c = cloud(p - vec2(mod(t * 1.0 + 44.0, grid + 26.0) - 13.0, 9.0 + 0.6 * sin(t * 0.8)), 0.5, cream, cool, rim);
	o = mix(o, c.rgb, c.a * (1.0 - wet));
	// L'averse : des gouttes penchées, puis le gros nuage qui descend et se dandine.
	vec2 rain = p + vec2(p.y * 0.28, 0.0);
	float column = floor(rain.x / 4.0);
	float drop = mod(p.y - t * (34.0 + 12.0 * hash(vec2(column, 1.0))) + 40.0 * hash(vec2(column, 5.0)), 22.0);
	if (wet > 0.02 && p.y > 19.0 && mod(floor(rain.x), 4.0) < 1.0 && drop < 5.0) {
		o = mix(o, drop > 3.0 ? vec3(0.92, 0.98, 1.0) : vec3(0.58, 0.80, 0.96), wet);
	}
	vec2 q = p - vec2(mid + 1.2 * sin(t * 1.1), 14.0 + 0.8 * sin(t * 2.2) - (1.0 - smoothstep(0.0, 0.8, wet)) * 34.0);
	q.y /= 1.0 + 0.05 * sin(t * 2.2);
	c = cloud(q, 1.55, mix(vec3(0.80, 0.85, 0.90), vec3(0.48, 0.52, 0.70), night), mix(vec3(0.60, 0.67, 0.76), vec3(0.34, 0.37, 0.56), night), vec3(0.24, 0.27, 0.38));
	if (c.a > 0.0) {
		o = c.rgb;
		vec2 f = floor(q + 0.5);
		bool shut = fract(t * 0.31) < 0.04;
		if (abs(f.x) == 4.0 && (shut ? f.y == 1.0 : f.y >= 0.0 && f.y <= 1.0) || f.y == 3.0 && abs(f.x) <= 1.0 || f.y == 4.0 && abs(f.x) == 2.0) {
			o = vec3(0.17, 0.18, 0.28);
		}
		if (f.y == 3.0 && (abs(f.x) == 5.0 || abs(f.x) == 6.0)) {
			o = vec3(0.92, 0.62, 0.66);
		}
	}
	// La colline et son herbe, qui se couche un peu sous le vent.
	float wind = sin(t * 1.6 + p.x * 0.35) * (0.7 + wet);
	float hill = 38.5 - 2.6 * sin(p.x * 0.075 + 0.6);
	float blade = mod(floor(p.x + wind), 5.0) < 1.0 ? 2.0 : 0.0;
	if (p.y > hill - blade) {
		vec3 grass = p.y < hill + 1.2 ? vec3(0.66, 0.86, 0.40) : p.y < hill + 4.0 + grain ? vec3(0.42, 0.72, 0.36) : vec3(0.27, 0.56, 0.34);
		o = mix(grass, grass * vec3(0.34, 0.40, 0.74), night) * mix(1.0, 0.82, wet);
		// Un éclat là où tombe une goutte.
		if (abs(p.y - hill - 1.0) < 1.0 && hash(vec2(floor(p.x / 3.0), floor(t * 7.0))) > 0.86) {
			o = mix(o, vec3(0.88, 0.96, 1.0), wet);
		}
	}
	float line = min(edge.x, edge.y);
	bool corner = edge.x + edge.y < 4.0;
	o = line < 1.0 || corner ? vec3(0.22, 0.14, 0.10) : line < 2.0 || edge.x + edge.y < 5.0 ? vec3(0.78, 0.55, 0.32) : o;
	COLOR = vec4(o, 1.0);
}
