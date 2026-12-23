// Peinture rupestre : le dessin d'un poisson réduit à deux ocres, usé par endroits.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform sampler2D art : source_color, filter_nearest;
uniform float lit = 0.0; // 1 = indifférent à la nuit

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 c = texture(art, UV);
	vec2 cell = floor(UV * 64.0);
	float worn = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.55);
	if (c.a < 0.5 || worn > 0.97) { discard; }
	float line = step(dot(c.rgb, vec3(0.3, 0.6, 0.1)), 0.16);
	ALBEDO = mix(vec3(0.62, 0.20, 0.09), vec3(0.16, 0.07, 0.06), line) * mix(day_tint.rgb, vec3(1.0), lit);
}
