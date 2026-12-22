// Polygones de l'eau du monde, partagés par l'eau et par les poissons qui nagent dessous.

// Distance à la rive et courant (tools/bake_shore.gd), sur shore_span mètres centrés sur l'origine.
uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform float shore_span = 341.0;
// Trois carrés de polygones : nappes, éclats de lumière, écume.
uniform sampler2D mosaic : filter_nearest, repeat_enable;

// Vitesse du courant, en mètres par seconde.
uniform float current = 0.55;

const float TEXELS = 256.0;   // pixels d'un carré
const float DENSITY = 25.6;   // pixels par mètre, comme l'herbe et la terre
const float SHEETS = 0.0;
const float GLINTS = 1.0;
const float FOAM = 2.0;

float shore_at(vec2 p) {
	return texture(shore_map, p / shore_span + 0.5).r * 12.0;
}

// Polygone sous le pixel : distance au bord (en pixels), tirage, décalage vers son centre (en mètres).
vec4 shape_at(float sheet, vec2 px) {
	vec4 m = texelFetch(mosaic, ivec2(mod(px, TEXELS) + vec2(sheet * TEXELS, 0.0)), 0);
	return vec4(m.r * 25.5, m.g, (m.ba * 255.0 - 128.0) / (2.0 * DENSITY));
}

// Une génération de polygones portée par le courant. Renvoie le polygone et sa croissance (0 à 1).
vec4 drifting(float sheet, vec2 p, vec2 flow, float period, float turn, out float life) {
	float age = fract(TIME / period + turn);
	life = 1.0 - abs(age * 2.0 - 1.0);
	vec2 shift = flow * current * period * (age - 0.5);
	return shape_at(sheet, floor((p - shift + turn * vec2(13.7, 7.9)) * DENSITY));
}

// Éclats de lumière en p : 0 = rien, sinon leur force.
float glints(vec2 p, vec2 flow) {
	float shine = 0.0;
	for (int i = 0; i < 3; i++) {
		float life;
		vec4 g = drifting(GLINTS, p, flow, 7.0, float(i) / 3.0, life);
		float luck = fract(g.y * 17.3);
		float gap = 6.0 * (1.0 - smoothstep(0.0, 0.55, life - luck * 0.25));
		// Par bancs : la lumière accroche certaines zones et en laisse d'autres calmes.
		vec2 c = p + g.zw;
		float patchy = sin(c.x * 0.31 + TIME * 0.11) + sin(c.y * 0.43 - c.x * 0.17) + sin(c.y * 0.19 + 2.0);
		if (g.x > gap + 0.05 && luck * 2.8 - 0.8 < patchy) {
			shine = max(shine, luck < 0.3 ? 0.85 : 0.38);
		}
	}
	return shine;
}
