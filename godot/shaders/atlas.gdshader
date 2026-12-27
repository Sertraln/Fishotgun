// Carte des lacs, sous de gros nuages en pixel art : ceux du pays partent quand le FishoBus l'a présenté,
// ceux du volcan et de la Banquise quand on y a mis les pattes. Ils se dissipent en rétrécissant, à partir de là où est le lapin.
shader_type canvas_item;
uniform sampler2D areas : filter_nearest;
// 1 : tout est couvert, 0 : tout est levé. gust : d'où vient le vent qui les chasse, en mètres.
uniform float veil = 1.0;
// La même chose pour la Banquise, puis pour tout le reste.
uniform float rime = 1.0;
uniform float mist = 0.0;
uniform vec2 gust = vec2(0.0);
uniform float side = 341.0;
// Grande carte : une couronne de nuages, qui ne part jamais, cache le bout du monde.
uniform bool ring = false;
// Les nuages seuls, sur du vide : un voile à poser par-dessus les repères.
uniform bool only = false;
// La même chose pour les alentours, dessinés à travers une image « wide » fois plus large.
uniform float wide = 3.52;
varying float span;

const float PUFF = 15.0;

void vertex() {
	// La transparence dit quelle carte on colorie.
	span = COLOR.a < 0.9 ? wide : 1.0;
	COLOR.a = 1.0;
}

vec2 dice(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Épaisseur des nuages en « m » : des boules serrées, qui flottent sur place.
float cloud(vec2 m) {
	vec2 g = m / PUFF;
	float high = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 n = floor(g) + vec2(float(i % 3 - 1), float(i / 3 - 1));
		vec2 r = dice(n);
		vec2 at = n + 0.5 + (r - 0.5) * 0.7;
		vec2 spot = at * PUFF;
		if (ring && max(abs(spot.x), abs(spot.y)) > 176.0) {
			high = max(high, 0.86 + 0.26 * r.y - length(g - at - 0.08 * sin(TIME * vec2(0.5, 0.7) + r * 6.28)));
			continue;
		}
		float lake = texture(areas, clamp(spot / side + 0.5, 0.001, 0.999)).r * 255.0 / 25.0;
		// Le pays du volcan a trois lacs : 1, 7 et 8.
		bool lava = spot.x > 6.0 && spot.y > -110.0 && max(spot.x, spot.y) < 238.0 && (abs(lake - 1.0) < 0.3 || abs(lake - 7.5) < 0.8);
		bool snow = spot.y < -6.0 && spot.y > -210.0 && abs(lake - 6.0) < 0.3;
		float over = lava ? veil : snow ? rime : mist;
		if (over <= 0.0) {
			continue;
		}
		at += 0.10 * sin(TIME * vec2(0.5, 0.7) + r * 6.28);
		float gone = smoothstep(0.0, 0.4, (1.0 - over) * 1.4 - length(spot - gust) / 260.0);
		high = max(high, (0.80 + 0.32 * r.y) * (1.0 - gone) - length(g - at));
	}
	return high;
}

void fragment() {
	COLOR.a = only ? 0.0 : 1.0;
	if (span < 1.5 && !only) {
		// Parmi les 4 pixels de l'atlas sous ce gros pixel, celui qui ressemble le plus à leur moyenne.
		ivec2 size = textureSize(TEXTURE, 0);
		ivec2 at = ivec2(floor(UV * vec2(size) + 0.01));
		vec3 found[4];
		vec3 mean = vec3(0.0);
		for (int i = 0; i < 4; i++) {
			found[i] = texelFetch(TEXTURE, clamp(at + ivec2(i % 2 - 1, i / 2 - 1), ivec2(0), size - 1), 0).rgb;
			mean += found[i] / 4.0;
		}
		vec3 best = found[0];
		for (int i = 0; i < 4; i++) {
			if (distance(found[i], mean) < distance(best, mean)) {
				best = found[i];
			}
		}
		COLOR.rgb = best;
	}
	vec2 m = (UV - 0.5) * span * side;
	if (mist > 0.0 || (veil > 0.0 && m.x > -20.0 && m.y > -130.0) || (rime > 0.0 && m.y < -20.0) || (ring && max(abs(m.x), abs(m.y)) > 140.0)) {
		float high = cloud(m);
		if (high > 0.0) {
			COLOR.a = 1.0;
			// Le dessus de chaque boule prend le soleil, son ventre est bleuté.
			COLOR.rgb = cloud(m + vec2(0.0, 4.5)) <= 0.0 ? vec3(0.62, 0.73, 0.84) : high > 0.44 ? vec3(1.0) : high > 0.22 ? vec3(0.93, 0.965, 0.985) : vec3(0.82, 0.89, 0.945);
		} else if (cloud(m + vec2(-5.0, -10.0)) > 0.0) {
			COLOR.rgb *= vec3(0.66, 0.72, 0.80);
		}
	}
}
