// Ciel peint de Fishotgun (skybox.png). L'image n'est pas au format panoramique 2:1
// attendu par Godot : on place nous-mêmes la ligne d'horizon de l'image sur l'horizon du jeu.
// Cycle jour/nuit : le ciel peint est teinté (aube, crépuscule) puis remplacé la nuit
// par un dégradé bleu nuit avec des étoiles.
shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear, repeat_enable;
// Hauteur (0 = haut de l'image, 1 = bas) de la ligne d'horizon dans l'image.
uniform float horizon_v = 0.8;
// Part de l'image (depuis le haut) visible au zénith : 0 = tout en haut de l'image.
uniform float zenith_v = 0.02;
uniform float brightness = 1.0;
uniform vec3 night_top : source_color = vec3(0.02, 0.03, 0.12);
uniform vec3 night_horizon : source_color = vec3(0.10, 0.14, 0.32);

// Réglés par scripts/day_night.gd.
global uniform vec4 day_tint;
global uniform float night_amount;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float u = atan(d.x, -d.z) / TAU + 0.5;
	float el = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5); // -1 (nadir) à 1 (zénith)
	float v;
	if (el >= 0.0) {
		v = mix(horizon_v, zenith_v, pow(el, 0.8));
	} else {
		v = mix(horizon_v, 0.99, -el);
	}
	vec3 day = texture(sky_tex, vec2(u, v)).rgb * brightness * day_tint.rgb;
	// Nuit : dégradé + étoiles pixelisées (grille fixe sur la sphère).
	vec3 night = mix(night_horizon, night_top, clamp(el * 1.5, 0.0, 1.0));
	vec2 cell = floor(vec2(u * 900.0, el * 220.0));
	float star = step(0.996, hash(cell)) * smoothstep(0.05, 0.3, el);
	star *= 0.6 + 0.4 * sin(TIME * 2.0 + hash(cell + 7.0) * 30.0);
	night += vec3(star);
	COLOR = mix(day, night, night_amount);
}
