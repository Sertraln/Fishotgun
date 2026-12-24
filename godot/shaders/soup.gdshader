// La soupe de Mamie, vue de dessus, en gros pixels : elle frémit et tourne avec la louche.
// cold = 1 : la même, oubliée dans une assiette, terne et figée sous sa peau.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
uniform float turn = 0.0;
uniform float cold = 0.0;
uniform float grain = 46.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}
void fragment() {
	vec2 q = (floor(UV * grain) + 0.5) / grain * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) { discard; }
	float t = TIME * (1.0 - cold);
	// Le milieu tourne plus vite que le bord : les traînées s'enroulent.
	float a = turn * (1.25 - 0.45 * r) + 0.5 * r;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
	float n = noise(p * 3.2 + vec2(t * 0.22, -t * 0.16)) + 0.45 * noise(p * 7.0 - vec2(t * 0.4, 0.0));
	vec3 c = mix(vec3(0.80, 0.33, 0.09), vec3(0.93, 0.47, 0.13), step(0.52, n));
	c = mix(c, vec3(0.99, 0.62, 0.23), step(0.86, n));
	// Les yeux du bouillon : de petites gouttes d'huile dorées.
	vec2 cell = floor(p * 4.6);
	vec2 at = fract(p * 4.6) - 0.5 - 0.5 * (vec2(hash(cell), hash(cell + 9.0)) - 0.5);
	float drop = 0.10 + 0.14 * hash(cell + 3.0);
	if (hash(cell + 5.0) > 0.62 && length(at) < drop) {
		c = length(at) > drop - 0.07 ? vec3(1.0, 0.78, 0.36) : vec3(1.0, 0.68, 0.27);
	}
	// Les ronds que laissent les bulles en crevant.
	vec2 pot = floor(p * 3.0 + 0.5);
	float beat = t * 0.55 + hash(pot) * 7.0;
	float k = fract(beat);
	vec2 off = 0.5 * (vec2(hash(pot + floor(beat)), hash(pot - floor(beat))) - 0.5);
	float ring = abs(length(fract(p * 3.0 + 0.5) - 0.5 - off) - 0.42 * k);
	if (cold < 0.5 && ring < 0.045 && k < 0.8) { c = vec3(1.0, 0.80, 0.42); }
	// L'écume se ramasse au bord.
	float foam = r + 0.09 * noise(p * 9.0 + t * 0.2);
	if (foam > 0.97) { c = vec3(1.0, 0.86, 0.60); }
	if (cold > 0.5) {
		c = mix(c, vec3(0.70, 0.45, 0.24), 0.68);
		// Une peau s'est formée dessus.
		if (noise(p * 2.6 + 20.0) > 0.55) { c = mix(c, vec3(0.86, 0.66, 0.42), 0.55); }
	}
	ALBEDO = c;
}
