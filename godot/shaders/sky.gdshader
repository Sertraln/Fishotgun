// Ciel peint de Fishotgun (skybox.png). L'image n'est pas au format panoramique 2:1
// attendu par Godot : on place nous-mêmes la ligne d'horizon de l'image sur l'horizon du jeu.
shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear, repeat_enable;
// Hauteur (0 = haut de l'image, 1 = bas) de la ligne d'horizon dans l'image.
uniform float horizon_v = 0.8;
// Part de l'image (depuis le haut) visible au zénith : 0 = tout en haut de l'image.
uniform float zenith_v = 0.02;
uniform float brightness = 1.0;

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
	vec3 sky_color = texture(sky_tex, vec2(u, v)).rgb;
	float cloud = smoothstep(0.60, 0.62, sky_color.r);
	vec3 gradient = mix(vec3(1.0, 0.79, 0.46), vec3(0.09, 0.64, 0.74), smoothstep(-0.2, 0.21, el));
	gradient = mix(gradient, vec3(0.035,0.27,0.49), smoothstep(0.16,0.78,el));
	COLOR = mix(gradient, mix(vec3(1.0,0.69,0.46),vec3(1.0,0.94,0.76),step(0.80,sky_color.r)),cloud) * brightness;
}
