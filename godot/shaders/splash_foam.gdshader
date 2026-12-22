// Écume d'une éclaboussure, à plat sur l'eau : la planche de 8 images de l'équipe (water_splash.png).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
const float MOONLIT = 0.22;   // la nuit, l'écume reste plus claire que l'eau
uniform sampler2D sheet : filter_nearest, repeat_disable;
// De 0 à 1, menée par le script.
uniform float age = 0.0;
uniform vec3 foam_col = vec3(0.880, 0.955, 0.930);
uniform vec3 edge_col = vec3(0.400, 0.740, 0.820);

const vec2 FRAMES = vec2(4.0, 2.0);
const float SIDE = 32.0;   // pixels par image

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.y += swell_at(wp.xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
}

bool foam(vec2 cell, float frame) {
	if (any(lessThan(cell, vec2(0.0))) || any(greaterThanEqual(cell, vec2(SIDE)))) {
		return false;
	}
	vec2 corner = vec2(mod(frame, FRAMES.x), floor(frame / FRAMES.x));
	return crisp(sheet, (corner + (cell + 0.5) / SIDE) / FRAMES).a > 0.5;
}

void fragment() {
	float frame = min(floor(age * FRAMES.x * FRAMES.y), FRAMES.x * FRAMES.y - 1.0);
	vec2 cell = floor(UV * SIDE);
	bool top = foam(cell, frame);
	// Un pixel plus clair que l'eau sous chaque morceau, pour l'épaisseur.
	if (!top && !foam(cell - vec2(0.0, 1.0), frame)) {
		discard;
	}
	ALBEDO = (top ? foam_col : edge_col) * (day_tint.rgb + MOONLIT * night_amount);
}
