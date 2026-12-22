// Vol et clignotement d'une luciole, partagés par son halo et sa lueur au sol.
// Garder les mêmes formules que flight() et beat() dans fireflies.gd, qui placent les lampes.
// data = INSTANCE_CUSTOM : (graine, vitesse de vol, rythme du clignotement, taille).
uniform float clock = 0.0;
// 0 le jour, 1 la nuit.
uniform float night = 1.0;

vec3 flight(vec4 data) {
	float seed = data.x * TAU;
	float t = clock * data.y + seed * 7.0;
	return vec3(
		0.9 * sin(t) + 0.35 * sin(t * 2.3 + seed),
		0.28 * sin(t * 1.7 + seed * 3.0),
		0.9 * cos(t * 0.8 + seed) + 0.35 * sin(t * 1.9));
}

// Clignotement lent, chacune à son rythme.
float beat(vec4 data) {
	return 0.5 + 0.5 * sin(clock * data.z + data.x * TAU * 5.0);
}

// La lumière ne s'éteint jamais tout à fait.
float brightness(float b) {
	return mix(0.12, 1.0, smoothstep(0.0, 1.0, b)) * night;
}
