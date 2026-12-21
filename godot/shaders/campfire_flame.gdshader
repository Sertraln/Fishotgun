// Flammes douces en couches, face caméra autour de l'axe vertical.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
// Nombre de gros pixels sur la largeur de la flamme.
uniform float grain = 44.0;
// Décalage pour que deux feux ne bougent pas ensemble.
uniform float phase = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Une pointe de flamme : base ronde, sommet effilé. p en repère [-1,1] x [0,1].
float tongue(vec2 p, float center, float height, float width, float speed, float shift, float t) {
	float y = max(p.y / (height * (1.0 + 0.13 * sin(t * speed * 1.6 + shift))), 0.0);
	float x = p.x - center * (1.0 - 0.12 * y) - 0.11 * sin(p.y * 5.0 - t * speed * 1.5 + shift) * p.y;
	float profile = width * sqrt(clamp(1.0 - y, 0.0, 1.0)) * (1.0 - 0.35 * y) * (0.72 + 0.9 * min(y, 0.35));
	return (profile - abs(x)) / 0.3 - 2.0 * max(0.0, y - 1.0);
}

// Union douce de deux formes.
float blend(float a, float b) {
	float h = clamp(0.5 + 0.5 * (a - b) / 0.5, 0.0, 1.0);
	return mix(b, a, h) + 0.5 * h * (1.0 - h);
}

void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 wp = MODEL_MATRIX[3].xyz + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
}
void fragment() {
	float t = TIME + phase;
	vec2 uv = (floor(UV * grain) + 0.5) / grain;
	vec2 p = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y);
	// Un corps central large et plein, et une pointe plus basse de chaque côté.
	float f = tongue(p, 0.02, 0.78, 0.50, 1.6, 0.0, t);
	f = blend(f, tongue(p, -0.36, 0.60, 0.27, 1.4, 2.0, t));
	f = blend(f, tongue(p, 0.38, 0.64, 0.26, 1.5, 4.1, t));
	f = f * (1.0 - 0.45 * p.y) + (noise(vec2(p.x * 3.0, p.y * 3.0 - t * 1.3)) - 0.5) * 0.22;
	// Bas arrondi, qui se fond dans les bûches.
	f -= 1.6 * max(0.0, 0.5 * p.x * p.x + 0.06 - p.y);
	// Cœur clair commun aux pointes, puis couches jaune, orange et rouge vers le bord.
	float heat = f + 0.35 * exp(-p.x * p.x * 6.0 - pow(p.y - 0.2, 2.0) * 9.0) * smoothstep(0.0, 0.3, f);
	vec3 c = mix(vec3(0.86, 0.17, 0.10), vec3(0.97, 0.40, 0.10), smoothstep(0.16, 0.27, heat));
	c = mix(c, vec3(1.0, 0.64, 0.16), smoothstep(0.46, 0.58, heat));
	c = mix(c, vec3(1.0, 0.86, 0.36), smoothstep(0.84, 0.97, heat));
	c = mix(c, vec3(1.0, 0.97, 0.74), smoothstep(1.28, 1.42, heat));
	ALBEDO = c;
	ALPHA = smoothstep(0.0, 0.12, f) * 0.95;
}
