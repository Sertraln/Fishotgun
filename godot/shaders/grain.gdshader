// Une particule dessinée (CPUParticles3D des objets) : elle regarde la caméra et garde la taille de son objet.
// shape : 0 braise carrée, 1 bulle, 2 goutte, 3 étoile, 4 flocon, 5 la lettre Z d'un ronflement, 6 volute de fumée.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
uniform int shape = 0;
varying vec4 ink;

void vertex() {
	ink = COLOR;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 wp = MODEL_MATRIX[3].xyz + (side * VERTEX.x + up * VERTEX.y) * size;
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 c = ink.rgb;
	float r = length(p);
	if (shape == 1) {
		if (r > 1.0) { discard; }
		c = r > 0.72 ? c * 0.62 : length(p + vec2(0.3, 0.3)) < 0.26 ? vec3(1.0) : c;
	} else if (shape == 2) {
		// Une goutte : le ventre en bas, la pointe en haut.
		float belly = length(p - vec2(0.0, 0.35)) - 0.60;
		float t = clamp((0.35 - p.y) / 1.3, 0.0, 1.0);
		if (min(belly, p.y < 0.35 ? abs(p.x) - 0.58 * pow(1.0 - t, 1.4) : 1.0) > 0.0) { discard; }
		c = length(p - vec2(-0.2, 0.28)) < 0.17 ? vec3(1.0) : p.x + p.y * 0.4 > 0.42 ? c * 0.68 : c;
	} else if (shape == 3) {
		p = abs(p);
		if (pow(p.x, 0.55) + pow(p.y, 0.55) > 1.0) { discard; }
		c = r < 0.28 ? vec3(1.0) : c;
	} else if (shape == 4) {
		float a = mod(atan(p.y, p.x) + PI / 6.0, PI / 3.0) - PI / 6.0;
		vec2 q = vec2(cos(a), abs(sin(a))) * r;
		if (q.y > 0.17 || r > 1.0) { discard; }
	} else if (shape == 5) {
		vec2 q = floor((UV * 5.0));
		if (!(q.y < 1.0 || q.y > 3.0 || q.x + q.y == 4.0)) { discard; }
	} else if (shape == 6) {
		float d = min(length(p - vec2(-0.3, 0.2)) - 0.52, min(length(p - vec2(0.32, 0.12)) - 0.46, length(p - vec2(0.0, -0.3)) - 0.48));
		if (d > 0.0) { discard; }
		c *= p.y > 0.35 ? 0.86 : 1.0;
	}
	// Elle s'efface en trame, sans mélange.
	ivec2 at = ivec2(FRAGCOORD.xy);
	float dots = float(((at.x & 1) * 2 + (at.y & 1) * 3) & 3) / 4.0 + 0.125;
	if (ink.a < dots) { discard; }
	ALBEDO = c;
}
