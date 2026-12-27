// Peaux spéciales, partagées par les poissons (carnet, prise, dans les bras) et les armes au niveau 7.
// 1 shiny, 2 golden, 3 celestial, 4 arc-en-ciel, 5 radioactif, 6 ectoplasme, 7 magma, 8 aurore, 9 nacre.
float skin_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float skin_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(skin_hash(i), skin_hash(i + vec2(1.0, 0.0)), f.x), mix(skin_hash(i + vec2(0.0, 1.0)), skin_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 skin_ramp(float v, vec3 a, vec3 b, vec3 c, vec3 d) {
	return v < 0.33 ? mix(a, b, v * 3.0) : v < 0.66 ? mix(b, c, v * 3.0 - 1.0) : mix(c, d, min(v * 3.0 - 2.0, 1.0));
}

vec3 skin_hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

// c : couleur d'origine ; p : place sur l'objet, en gros pixels ; t : secondes.
vec3 reskin(vec3 c, int id, vec2 p, float t) {
	float v = clamp(dot(c, vec3(0.30, 0.55, 0.15)), 0.0, 1.0);
	p = floor(p);
	if (id == 1) {
		// Mêmes formes, autre livrée : les teintes tournent d'un gros tiers.
		float i = dot(c, vec3(0.596, -0.274, -0.322));
		float q = dot(c, vec3(0.211, -0.523, 0.312));
		vec2 r = mat2(vec2(-0.63, 0.78), vec2(-0.78, -0.63)) * vec2(i, q) * 1.15;
		vec3 o = v * 1.06 + vec3(0.956 * r.x + 0.621 * r.y, -0.272 * r.x - 0.647 * r.y, -1.106 * r.x + 1.703 * r.y);
		return clamp(mix(o, vec3(1.0), 0.06 * step(0.35, v)), 0.0, 1.0);
	}
	if (id == 2) {
		vec3 o = skin_ramp(v, vec3(0.26, 0.12, 0.02), vec3(0.80, 0.48, 0.06), vec3(1.0, 0.79, 0.20), vec3(1.0, 0.97, 0.72));
		// Un reflet blanc balaie le métal.
		float sweep = fract((p.x + p.y * 0.6) * 0.008 - t * 0.38);
		return mix(o, vec3(1.0, 1.0, 0.94), 0.85 * step(0.93, sweep) * step(0.12, v));
	}
	if (id == 3) {
		float cloud = skin_noise(p * 0.07 + vec2(t * 0.35, t * 0.2)) * 0.5;
		vec3 o = skin_ramp(clamp(v * 0.8 + cloud * 0.55 - 0.08, 0.0, 1.0), vec3(0.07, 0.05, 0.24), vec3(0.31, 0.18, 0.66), vec3(0.72, 0.42, 0.93), vec3(0.66, 0.96, 1.0));
		float star = skin_hash(floor(p / 2.0));
		return mix(o, vec3(1.0, 0.98, 0.88), step(0.965, star) * step(0.12, v) * (0.5 + 0.5 * sin(t * 4.0 + star * 900.0)));
	}
	if (id == 4) {
		vec3 band = skin_hue(floor(fract(p.y * 0.018 - t * 0.22) * 7.0) / 7.0);
		return mix(vec3(v), band, 0.72) * (0.55 + 0.7 * v) + 0.10;
	}
	if (id == 5) {
		float beat = 0.5 + 0.5 * sin(t * 2.6 + p.y * 0.05);
		float spot = step(0.62, skin_noise(p * 0.16));
		vec3 o = skin_ramp(v, vec3(0.05, 0.08, 0.06), vec3(0.15, 0.24, 0.13), vec3(0.40, 0.62, 0.14), vec3(0.84, 1.0, 0.42));
		return mix(o, vec3(0.62, 1.0, 0.16), spot * (0.55 + 0.45 * beat));
	}
	if (id == 6) {
		float veil = skin_noise(p * vec2(0.10, 0.05) + vec2(0.0, t * 1.5));
		vec3 o = skin_ramp(v, vec3(0.10, 0.18, 0.30), vec3(0.22, 0.56, 0.66), vec3(0.50, 0.92, 0.86), vec3(0.95, 1.0, 0.98));
		return mix(o, vec3(0.80, 0.72, 1.0), 0.75 * smoothstep(0.56, 0.74, veil));
	}
	if (id == 7) {
		float crack = abs(skin_noise(p * 0.11 + vec2(0.0, t * 0.12)) - 0.5) + 0.10 * skin_noise(p * 0.4);
		vec3 rock = skin_ramp(v, vec3(0.10, 0.07, 0.08), vec3(0.22, 0.16, 0.18), vec3(0.36, 0.28, 0.30), vec3(0.60, 0.48, 0.46));
		float heat = 0.75 + 0.25 * sin(t * 2.0 + p.y * 0.08);
		return crack < 0.105 ? vec3(1.0, 0.86, 0.34) * heat : crack < 0.17 ? vec3(0.98, 0.40, 0.08) * heat : rock;
	}
	if (id == 8) {
		// Des rideaux de lumière qui ondulent sur une nuit bleue.
		float veil = skin_noise(vec2(p.x * 0.05 + t * 0.25, p.y * 0.02));
		float curtain = 0.5 + 0.5 * sin(p.y * 0.12 + veil * 7.0 - t * 1.2);
		vec3 night = skin_ramp(v, vec3(0.03, 0.06, 0.16), vec3(0.08, 0.20, 0.36), vec3(0.14, 0.42, 0.52), vec3(0.72, 1.0, 0.92));
		return mix(night, mix(vec3(0.25, 1.0, 0.62), vec3(0.78, 0.42, 1.0), veil), 0.7 * smoothstep(0.45, 0.95, curtain) * (0.35 + v));
	}
	if (id == 9) {
		// Une perle : blanc crémeux, irisé de rose, de vert et de bleu.
		float sheen = fract(p.x * 0.006 + p.y * 0.009 + v * 0.55 + skin_noise(p * 0.05) * 0.5 + t * 0.08);
		vec3 o = skin_ramp(v, vec3(0.34, 0.28, 0.42), vec3(0.70, 0.64, 0.78), vec3(0.93, 0.88, 0.94), vec3(1.0, 0.99, 0.97));
		return clamp(o * (0.80 + 0.32 * skin_hue(sheen)) + 0.04, 0.0, 1.0);
	}
	return c;
}
