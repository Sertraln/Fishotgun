// Ciel de Fishotgun, façon Animal Crossing : dégradé bleu franc et nuages ronds qui dérivent.
// use_painted = true remet la skybox peinte d'origine (skybox.png).
// Cycle jour/nuit : teinte de l'heure (aube, crépuscule), puis nuit étoilée.
shader_type sky;

uniform bool use_painted = false;
uniform sampler2D sky_tex : source_color, filter_linear, repeat_enable;
// Skybox peinte : hauteur (0 = haut de l'image, 1 = bas) de la ligne d'horizon dans l'image.
uniform float horizon_v = 0.8;
uniform float zenith_v = 0.02;
uniform float brightness = 1.0;

uniform vec3 top_col : source_color = vec3(0.16, 0.42, 0.92);
uniform vec3 horizon_col : source_color = vec3(0.62, 0.84, 1.0);
uniform vec3 cloud_col : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.78, 0.86, 0.98);
uniform float cloud_speed = 0.004;
uniform vec3 night_top : source_color = vec3(0.02, 0.03, 0.12);
uniform vec3 night_horizon : source_color = vec3(0.10, 0.14, 0.32);

// Réglés par scripts/day_night.gd.
global uniform vec4 day_tint;
global uniform float night_amount;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Nuages "en boules" : chaque nuage est une grappe de 5 cercles posés sur une base plate.
// Renvoie (couverture, ombrage du bas).
vec2 clouds(float u, float el) {
	float cover = 0.0;
	float shade = 0.0;
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		float cu = fract(hash(vec2(fi, 1.0)) + TIME * cloud_speed * (0.6 + 0.4 * hash(vec2(fi, 9.0))));
		float ce = 0.05 + 0.30 * hash(vec2(fi, 2.0));
		float w = 0.06 + 0.05 * hash(vec2(fi, 3.0));
		// x : écart horizontal en unités comparables à l'élévation (u couvre 4 fois plus d'angle).
		float dx = u - cu;
		dx -= round(dx);
		dx *= 4.0;
		for (int j = 0; j < 5; j++) {
			float fj = float(j) - 2.0;
			float r = w * (0.55 + 0.35 * hash(vec2(fi, fj + 20.0))) * (1.0 - abs(fj) * 0.18);
			vec2 c = vec2(fj * w * 0.55, r * 0.45 + 0.01 * hash(vec2(fi, fj + 40.0)));
			float d = length(vec2(dx, el - ce) - c);
			float inside = 1.0 - smoothstep(r - 0.004, r, d);
			// Base plate du nuage.
			inside *= step(ce, el);
			cover = max(cover, inside);
		}
		shade = max(shade, cover * (1.0 - smoothstep(0.0, w * 0.5, el - ce)));
	}
	return vec2(cover, shade);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float u = atan(d.x, -d.z) / TAU + 0.5;
	float el = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5); // -1 (nadir) à 1 (zénith)
	vec3 day;
	if (use_painted) {
		float v = el >= 0.0 ? mix(horizon_v, zenith_v, pow(el, 0.8)) : mix(horizon_v, 0.99, -el);
		day = texture(sky_tex, vec2(u, v)).rgb * brightness;
	} else {
		day = mix(horizon_col, top_col, smoothstep(0.0, 0.6, max(el, 0.0)));
		if (el > 0.0) {
			vec2 c = clouds(u, el);
			day = mix(day, mix(cloud_col, cloud_shade, c.y), c.x);
		}
	}
	day *= day_tint.rgb;
	// Nuit : dégradé + étoiles pixelisées (grille fixe sur la sphère).
	vec3 night = mix(night_horizon, night_top, clamp(el * 1.5, 0.0, 1.0));
	vec2 cell = floor(vec2(u * 900.0, el * 220.0));
	float star = step(0.996, hash(cell)) * smoothstep(0.05, 0.3, el);
	star *= 0.6 + 0.4 * sin(TIME * 2.0 + hash(cell + 7.0) * 30.0);
	night += vec3(star);
	COLOR = mix(day, night, night_amount);
}
