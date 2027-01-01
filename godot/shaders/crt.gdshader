// Le vieil écran de Papa : éteint, en manque de signal (neige noire et grise qui bouge), ou une vidéo de disquette.
shader_type spatial;
render_mode unshaded, shadows_disabled;

// 0 éteint, 1 neige, 2 vidéo ; entre deux, l'un grignote l'autre.
uniform float mode = 0.0;
uniform sampler2D video : source_color, filter_nearest;
// L'allumage : une ligne blanche au milieu, qui s'ouvre. 1 : grand ouvert.
uniform float open = 1.0;

float dice(vec2 p) {
	// Sans sinus : avec lui, la neige se rangeait en lignes de travers.
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	// L'écran est un peu bombé.
	vec2 p = UV - 0.5;
	vec2 bulge = p * (1.0 + 0.16 * dot(p, p)) + 0.5;
	vec2 dot_ = floor(bulge * vec2(176.0, 132.0));
	float tick = floor(TIME * 22.0);
	float grain = dice(dot_ + mod(tick, 97.0) * vec2(37.0, 91.0));
	// Des paquets de points traînent en ligne, comme sur une vraie télé.
	grain = mix(grain, dice(vec2(floor(dot_.x / 5.0), dot_.y) + mod(tick, 89.0) * vec2(53.0, 17.0)), 0.35);
	float snow = 0.05 + 0.62 * grain * grain;
	// Deux bandes qui montent, une claire et une sombre.
	float up = fract(bulge.y + TIME * 0.11);
	snow *= 1.0 + 0.55 * smoothstep(0.10, 0.0, abs(up - 0.3)) - 0.75 * smoothstep(0.07, 0.0, abs(up - 0.72));
	// De temps en temps, une ligne décroche.
	snow += 0.22 * step(0.985, dice(vec2(dot_.y, floor(TIME * 7.0))));
	vec3 image = vec3(snow);
	if (mode > 1.0) {
		float slip = 0.004 * (dice(vec2(dot_.y, tick)) - 0.5) + 0.05 * smoothstep(0.04, 0.0, abs(up - 0.5)) * (grain - 0.5);
		vec3 tape = texture(video, bulge + vec2(slip, 0.0)).rgb;
		tape = mix(tape, vec3(dot(tape, vec3(0.3, 0.6, 0.1))), 0.35) * vec3(1.04, 1.0, 0.9) + 0.05 * (grain - 0.5);
		image = mix(image, tape, step(dice(floor(dot_ / 6.0)), mode - 1.0));
	}
	vec3 off = vec3(0.045, 0.055, 0.055) + 0.10 * smoothstep(0.30, 0.0, length(p - vec2(-0.22, -0.25)));
	image *= 0.88 + 0.12 * step(0.5, fract(bulge.y * 66.0));
	image *= 1.0 - 1.1 * dot(p, p);
	// Allumé : une fente de lumière, puis toute l'image.
	float slit = step(abs(p.y), 0.5 * max(open, 0.012));
	image = mix(image, vec3(0.95), (1.0 - open) * 0.8) * slit;
	ALBEDO = mix(off, image, step(0.5, mode));
}
