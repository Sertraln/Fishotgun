// Le nuage de la Théière (scripts/cloud_isle.gd) : un cumulus en grands aplats, blanc au soleil et bleu à l'ombre, qui
// respire. « fluff » : le même, un peu plus gros et troué, pour un bord en flocons (une couche par valeur).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform float fluff = 0.0;
varying vec3 at;
varying vec3 up;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(41.3, 289.1, 97.7))) * 43758.5);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)));
	vec4 b = vec4(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	at = VERTEX;
	up = NORMAL;
	// Le dessus, où l'on marche, ne bouge pas.
	float still = (1.0 - smoothstep(0.10, 0.45, abs(VERTEX.y))) * (1.0 - smoothstep(5.2, 5.9, length(VERTEX.xz)));
	VERTEX += NORMAL * (0.07 * sin(TIME * 0.7 + VERTEX.x * 0.9 + VERTEX.z * 0.6) + fluff) * (1.0 - still);
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 n = normalize(up);
	float lump = noise(at * 1.7 + vec3(TIME * 0.10, 0.0, TIME * 0.06));
	if (fluff > 0.0 && noise(at * 2.1 + vec3(TIME * 0.16, TIME * 0.05, 0.0)) < 0.44 + fluff * 0.9) {
		discard;
	}
	// Le haut prend la lumière ; le ventre, de plus en plus bleu, la perd.
	float light = dot(n, normalize(vec3(0.42, 0.78, 0.46))) + 0.38 * (lump - 0.5) + 0.05 * clamp(at.y + 1.0, -5.0, 3.0);
	vec3 col = mix(vec3(0.470, 0.590, 0.800), vec3(0.655, 0.775, 0.925), smoothstep(-0.62, -0.50, light));
	col = mix(col, vec3(0.835, 0.915, 0.985), smoothstep(-0.12, 0.0, light));
	col = mix(col, vec3(1.0), smoothstep(0.34, 0.44, light));
	// Le sol : de grandes ombres pâles qui passent, plus denses au pied des tours.
	if (n.y > 0.45 && at.y < 0.6) {
		float pass = noise(at * vec3(0.75, 0.0, 0.75) + vec3(TIME * 0.09, 0.0, TIME * 0.05)) * 0.7 + noise(at * 2.3) * 0.3 + 0.22 * smoothstep(2.4, 6.2, length(at.xz));
		col = pass > 0.66 ? vec3(0.745, 0.845, 0.955) : pass > 0.50 ? vec3(0.865, 0.930, 0.995) : col;
	}
	ALBEDO = col * day_tint.rgb;
}
