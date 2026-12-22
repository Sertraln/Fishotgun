// Cascade du volcan : l'eau claire et chaude du haut rejoint le bleu du lac d'en bas,
// en polygones qui tombent de plus en plus vite (UV.x en mètres, UV.y = 0 en haut, 1 en bas).
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform vec3 top_col = vec3(0.50, 0.84, 0.90);
uniform vec3 low_col = vec3(0.150, 0.480, 0.660);
uniform vec3 foam_col = vec3(0.90, 0.97, 0.96);

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

vec4 plate(float sheet, vec2 at) {
	return texelFetch(mosaic, ivec2(mod(floor(at * 25.6), 256.0) + vec2(sheet * 256.0, 0.0)), 0);
}

void fragment() {
	// Racine : une plaque accélère en tombant.
	float drop = sqrt(UV.y) * 9.0;
	vec4 sheet = plate(0.0, vec2(UV.x, (drop - TIME * 4.2) * 0.42));
	vec4 foam = plate(2.0, vec2(UV.x * 1.3, (drop - TIME * 5.4) * 0.5));
	vec3 col = mix(top_col, low_col, smoothstep(0.1, 0.9, UV.y + 0.25 * (fract(sheet.g * 7.0) - 0.5)));
	col *= 0.93 + 0.16 * fract(sheet.g * 5.3);
	float white = 0.30 + 0.35 * smoothstep(0.55, 1.0, UV.y) + 0.5 * (1.0 - smoothstep(0.0, 0.10, UV.y));
	if (fract(foam.g * 9.1) < white && foam.r > 0.01) {
		col = mix(col, foam_col, 0.85);
	}
	ALBEDO = col * day_tint.rgb;
}
