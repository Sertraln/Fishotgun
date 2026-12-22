// Ciel de Fishotgun : paliers de couleur horizontaux aux bords taillés en facettes basses et larges,
// nuages en poissons d'écailles, soleil, lune à phases, étoiles pixelisées et étoiles filantes.
// Couleurs, astres et météo sont réglés par scripts/sky_dome.gd.
// use_painted = true remet la skybox peinte d'origine (skybox.png).
shader_type sky;

uniform bool use_painted = false;
uniform sampler2D sky_tex : source_color, filter_linear, repeat_enable;
// Skybox peinte : hauteur (0 = haut de l'image, 1 = bas) de la ligne d'horizon dans l'image.
uniform float horizon_v = 0.8;
uniform float zenith_v = 0.02;
uniform float brightness = 1.0;
global uniform vec4 day_tint;

// Dessinées par script (sky_facets, sky_clouds, sky_bodies).
uniform sampler2D facet_tex : filter_nearest, repeat_enable;
uniform sampler2D cloud_tex : filter_nearest;
uniform sampler2D body_tex : filter_nearest;

uniform vec3 top_col : source_color = vec3(0.12, 0.34, 0.74);
uniform vec3 mid_col : source_color = vec3(0.24, 0.56, 0.85);
uniform vec3 low_col : source_color = vec3(0.63, 0.86, 0.88);
// Lueur du côté du soleil, à l'aube et au couchant.
uniform vec3 glow_col : source_color = vec3(1.0, 0.7, 0.4);
uniform float glow = 0.0;
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.55, 0.72, 0.88);

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.5);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
// 0 = nouvelle lune, 0.5 = pleine lune ; la partie éclairée grandit par la droite.
uniform float moon_phase = 0.5;
// 0 = aucune étoile, 1 = toutes ; elles s'allument une par une.
uniform float stars = 0.0;
// 0 = beau temps, 1 = pluie.
uniform float wet = 0.0;
// Temps qui fait dériver les nuages et scintiller les étoiles, en secondes.
uniform float clock = 0.0;
// Étoile filante : départ, sens de la chute, avancée (0 à 1 ; 0 = aucune).
uniform vec3 meteor_from = vec3(0.0, 1.0, 0.0);
uniform vec3 meteor_way = vec3(1.0, 0.0, 0.0);
uniform float meteor = 0.0;

const int CLOUDS = 27;
// Les derniers nuages de la liste ne viennent qu'avec la pluie.
const int FAIR_CLOUDS = 13;
// Image de chaque nuage dans sky_clouds : 0 à 3 poissons, 4 à 7 facettes, 8 à 11 nuages ordinaires.
const int KINDS[27] = int[](8, 1, 10, 4, 9, 0, 11, 9, 2, 8, 6, 3, 10, 8, 4, 9, 6, 10, 5, 8, 10, 9, 4, 8, 6, 10, 9);
// Côté d'un pixel du ciel, en radians (environ un tiers de degré).
const float PIXEL = 0.0061;
// Côté d'un pixel de nuage, plus gros que ceux des astres.
const float CLOUD_PIXEL = 0.0096;
// Hauteur d'un palier de couleur (1 = de l'horizon au zénith).
const float BAND = 0.045;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 gradient(float h) {
	vec3 c = mix(low_col, mid_col, smoothstep(0.0, 0.26, h));
	return mix(c, top_col, smoothstep(0.2, 0.75, h));
}

// Position de d dans une image de 32 x 32 px collée au ciel autour de dir (-16 à 16, y vers le haut).
vec2 on_disc(vec3 d, vec3 dir, float px) {
	vec3 right = normalize(cross(dir, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, dir);
	return dot(d, dir) > 0.5 ? vec2(dot(d, right), dot(d, up)) / px : vec2(99.0);
}

// Une étoile au plus par case d'un cube : 1 pixel, parfois 2 x 2, rarement une croix.
float star_field(vec3 d) {
	vec3 a = abs(d);
	vec2 p;
	float face;
	if (a.y >= a.x && a.y >= a.z) {
		p = d.xz / a.y;
		face = 0.0;
	} else if (a.x >= a.z) {
		p = d.yz / a.x;
		face = d.x > 0.0 ? 1.0 : 2.0;
	} else {
		p = d.xy / a.z;
		face = d.z > 0.0 ? 3.0 : 4.0;
	}
	vec2 px = floor((p + 1.0) * 190.0);
	vec2 cell = floor(px / 17.0);
	vec2 seed = cell + face * 41.0;
	float draw = hash(seed);
	// Environ la moitié des cases ; le reste du tirage donne l'ordre d'apparition.
	if (draw > 0.52 || draw / 0.52 > stars) {
		return 0.0;
	}
	vec2 at = 2.0 + floor(vec2(hash(seed + 3.1), hash(seed + 7.7)) * 13.0);
	vec2 q = px - cell * 17.0 - at;
	float kind = hash(seed + 11.3);
	float on = 0.0;
	if (kind > 0.93) {
		on = abs(q.x) + abs(q.y) <= 1.0 ? 1.0 : 0.0;
	} else if (kind > 0.6) {
		on = q.x >= 0.0 && q.x <= 1.0 && q.y >= 0.0 && q.y <= 1.0 ? 1.0 : 0.0;
	} else {
		on = q == vec2(0.0) ? 0.8 : 0.0;
	}
	// Scintillement en trois crans.
	float beat = sin(clock * (0.7 + kind) + draw * 90.0);
	return on * (0.75 + 0.25 * floor(beat * 1.5 + 0.5));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float u = atan(d.x, -d.z) / TAU + 0.5;
	float el = asin(clamp(d.y, -1.0, 1.0));
	float h = el / (PI * 0.5); // -1 (nadir) à 1 (zénith)
	if (use_painted) {
		float v = h >= 0.0 ? mix(horizon_v, zenith_v, pow(h, 0.8)) : mix(horizon_v, 0.99, -h);
		COLOR = texture(sky_tex, vec2(u, v)).rgb * brightness * day_tint.rgb;
	} else if (AT_CUBEMAP_PASS) {
		// Reflets : le dégradé seul suffit.
		COLOR = gradient(max(h, 0.0));
	} else {
		// Fond : chaque plaque prend une seule couleur, celle de son centre.
		vec3 plate = textureLod(facet_tex, vec2(u, 0.5 - h * 0.5), 0.0).rgb;
		// La hauteur avance par paliers : les plaques d'un même palier forment une bande horizontale.
		float ph = plate.r * 2.0 - 1.0 + (plate.b - 0.5) * 0.02;
		ph = (floor(ph / BAND) + 0.5) * BAND;
		vec3 c = gradient(max(ph, 0.0));
		float side = cos((plate.g - 0.5) * TAU - atan(sun_dir.x, -sun_dir.z));
		c = mix(c, glow_col, glow * smoothstep(-0.1, 1.0, side) * (1.0 - smoothstep(0.02, 0.36, ph)));
		c *= 1.0 + (plate.b - 0.5) * 0.035;

		vec3 bare = c;

		float clear = 1.0 - wet;
		if (h > 0.0) {
			if (stars > 0.0) {
				float s = star_field(d) * smoothstep(0.03, 0.16, h) * clear;
				c = mix(c, vec3(0.93, 0.92, 1.0), s);
			}
			if (meteor > 0.0) {
				// Traînée de pixels de plus en plus fine derrière la tête.
				vec3 across = normalize(cross(meteor_from, meteor_way));
				float along = floor(dot(d - meteor_from, meteor_way) / PIXEL);
				float off = floor(dot(d, across) / PIXEL + 0.5);
				float back = floor(meteor * 75.0) - along;
				if (dot(d, meteor_from) > 0.0 && along >= 0.0 && back >= 0.0 && back < 30.0) {
					float width = back < 3.0 ? 1.0 : 0.0;
					float tail = (1.0 - floor(back / 6.0) / 5.0) * (1.0 - smoothstep(0.75, 1.0, meteor));
					c = mix(c, vec3(0.86, 1.0, 0.95), tail * clear * (abs(off) <= width ? 1.0 : 0.0));
				}
			}
		}

		vec2 m = floor(on_disc(d, moon_dir, PIXEL)) + 16.0;
		if (m.x >= 0.0 && m.x < 32.0 && m.y >= 0.0 && m.y < 32.0 && stars > 0.0) {
			vec4 t = texelFetch(body_tex, ivec2(int(m.x), 31 - int(m.y)), 0);
			// Limite entre ombre et lumière : une demi-ellipse qui traverse le disque.
			vec2 q = (m - 15.5) / 13.2;
			float limb = sqrt(max(1.0 - q.y * q.y, 0.0));
			float edge = cos(moon_phase * TAU) * limb;
			float lit = moon_phase < 0.5 ? step(edge, q.x) : step(q.x, -edge);
			vec3 face = mix(vec3(0.62, 0.60, 0.80), vec3(1.0, 0.97, 0.85), smoothstep(0.55, 1.0, t.r));
			// Face à l'ombre : à peine visible, mais elle cache les étoiles.
			vec3 dim = mix(bare, vec3(0.42, 0.38, 0.62), 0.28);
			c = mix(c, mix(dim, face, lit), t.a * clear * smoothstep(0.0, 0.35, stars));
		}
		vec2 s = floor(on_disc(d, sun_dir, PIXEL * 1.15)) + 16.0;
		if (s.x >= 0.0 && s.x < 32.0 && s.y >= 0.0 && s.y < 32.0) {
			vec4 t = texelFetch(body_tex, ivec2(32 + int(s.x), 31 - int(s.y)), 0);
			vec3 core = mix(sun_col, vec3(1.0, 0.99, 0.9), smoothstep(0.7, 1.0, t.r) * 0.75);
			c = mix(c, core, t.a * clear);
		}

		// Nuages, du plus lointain au plus proche ; ils dérivent tous dans le même sens.
		if (h > -0.05) {
			for (int i = 0; i < CLOUDS; i++) {
				float fi = float(i);
				bool storm = i >= FAIR_CLOUDS;
				float share = storm ? smoothstep(0.15, 0.9, wet) : 1.0;
				if (share <= 0.0) {
					continue;
				}
				float r = hash(vec2(fi, 2.0));
				float size = (storm ? 1.25 : 0.9) + 0.2 * hash(vec2(fi, 3.0));
				// Beau temps : deux rondes régulières, une basse de sept nuages et une haute de six,
				// pour que les poissons ne se chevauchent pas. Averse : semis serré par-dessus.
				float cel = 0.17 + 0.08 * r;
				float caz = (fi + 0.3 * r) / 7.0 + clock * 0.0008;
				if (storm) {
					cel = 0.26 + 0.50 * r * r;
					caz = fi * 0.618034 + clock * 0.0011;
				} else if (i >= 7) {
					cel = 0.56 + 0.12 * r;
					caz = (fi + 0.4 * r) / 6.0 + clock * 0.0006;
				}
				float dx = u - caz;
				dx = (dx - round(dx)) * TAU * cos(cel);
				vec2 q = floor(vec2(dx, el - cel) / (CLOUD_PIXEL * size)) + vec2(24.0, 12.0);
				if (q.x < 0.0 || q.x > 47.0 || q.y < 0.0 || q.y > 23.0) {
					continue;
				}
				int kind = KINDS[i];
				vec4 t = texelFetch(cloud_tex, ivec2(int(q.x) + (kind % 4) * 48, 23 - int(q.y) + (kind / 4) * 24), 0);
				c = mix(c, mix(cloud_dark, cloud_lit, t.r), t.a * share);
			}
		}
		COLOR = c;
	}
}
