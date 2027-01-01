shader_type canvas_item;
// La vapeur des lacs chauds, devant toute la vue de qui y pêche (scripts/fishing/bait_hunt.gd). Dessinée dans la couche en
// gros pixels, sous le viseur et les cercles : on devine le poisson, on le perd, on le retrouve. Un tir y souffle un trou.
uniform vec2 screen = vec2(1280.0, 720.0);
// 0 : rien ; 1 : en plein.
uniform float shown = 0.0;
// Le trou : où, en pixels d'interface, et son souffle de 1 (vient de tirer) à 0.
uniform vec3 hole = vec3(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Une nappe de bouffées rondes qui se chevauchent. x : de combien on est dedans (négatif : dehors) ; y : à quelle hauteur
// de sa bouffée, de -1 (dessus) à 1 (ventre).
vec2 puffs(vec2 p, float some) {
	vec2 cell = floor(p);
	vec2 best = vec2(-1.0, 0.0);
	for (int i = 0; i < 9; i++) {
		vec2 c = cell + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
		float luck = hash(c + some);
		vec2 at = c + 0.5 + 0.38 * vec2(sin(luck * 40.0 + TIME * 0.35), cos(luck * 70.0 + TIME * 0.3));
		// Une grande nappe lente décide où elles gonflent.
		float big = mix(0.10, 0.92, smoothstep(0.22, 0.72, noise(c * 0.42 + some + vec2(TIME * 0.05, TIME * 0.11)))) * (0.75 + 0.5 * fract(luck * 13.0));
		float inside = big - distance(p, at);
		if (inside > best.x) {
			best = vec2(inside, (p.y - at.y) / max(big, 0.05));
		}
	}
	return best;
}

void fragment() {
	vec2 at = UV * screen;
	float clear = hole.z * (1.0 - smoothstep(110.0, 330.0 - 90.0 * hole.z, distance(at, hole.xy)));
	// Trois nappes, de la plus lointaine à la plus proche : chacune monte plus vite, en plus grosses bouffées.
	vec4 all = vec4(0.0);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		vec2 p = at / (135.0 + 62.0 * k) + vec2((k - 1.0) * TIME * 0.12 + k * 5.3, TIME * (0.16 + 0.09 * k));
		vec2 one = puffs(p, k * 17.0);
		if (one.x <= clear * 1.4) {
			continue;
		}
		// Le dessus au jour, le ventre à l'ombre, et un bord plus mince.
		vec3 tint = one.y < -0.25 ? vec3(1.0) : one.y < 0.45 ? vec3(0.925, 0.965, 0.985) : vec3(0.800, 0.875, 0.915);
		float a = one.x - clear * 1.4 < 0.07 ? 0.28 : 0.52;
		all = vec4(mix(all.rgb, tint, a / max(a + all.a * (1.0 - a), 0.001)), a + all.a * (1.0 - a));
	}
	vec3 col = all.rgb;
	float thick = all.a;
	COLOR = vec4(col, thick * shown);
}
