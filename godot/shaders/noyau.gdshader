// Le feu du cœur de lave : une roche liquide qui tourne sur elle-même, et qui gonfle à chaque battement.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
#include "res://shaders/battement.gdshaderinc"
varying vec3 at;
varying float thump;

void vertex() {
	at = VERTEX;
	thump = beat(TIME);
	VERTEX *= 1.0 + 0.085 * thump + 0.05 * (bruit(VERTEX * 6.0 + TIME * 0.9) - 0.5);
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 p = floor(at * 58.0) / 58.0;
	// Des courants qui s'enroulent : le bruit déplace le bruit.
	vec3 q = p * 5.5 + vec3(0.0, -TIME * 0.5, TIME * 0.22);
	float a = bruit(q + 2.4 * vec3(bruit(q * 0.8 + 7.0), bruit(q * 0.8 + 3.0), 0.0));
	float b = bruit(p * 13.0 + vec3(0.0, -TIME * 1.1, 0.0));
	float heat = a * 0.85 + b * 0.25 + 0.30 * thump;
	ALBEDO = heat < 0.38 ? vec3(0.80, 0.20, 0.07) : heat < 0.56 ? vec3(1.0, 0.43, 0.10) : heat < 0.76 ? vec3(1.0, 0.70, 0.18) : heat < 0.95 ? vec3(1.0, 0.90, 0.46) : vec3(1.0, 0.98, 0.82);
}
