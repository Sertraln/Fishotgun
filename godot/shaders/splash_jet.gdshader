// Couronne d'une éclaboussure : langues d'eau qui montent, s'ouvrent puis retombent.
// Une instance = une langue. INSTANCE_CUSTOM : x = angle (tours), y = hauteur (m), z = retard, w = départ (m).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
const float MOONLIT = 0.22;   // la nuit, l'écume reste plus claire que l'eau
// Secondes depuis l'impact, menées par le script.
uniform float age = 0.0;
uniform float life = 0.55;
uniform float spread = 0.9;
uniform vec3 low_col = vec3(0.235, 0.610, 0.720);
uniform vec3 mid_col = vec3(0.560, 0.800, 0.900);
uniform vec3 foam_col = vec3(0.880, 0.955, 0.930);
varying float up;
varying float shade;

void vertex() {
	float p = clamp((age - INSTANCE_CUSTOM.z) / life, 0.0, 1.0);
	float high = sin(pow(p, 0.7) * PI) * INSTANCE_CUSTOM.y;
	vec2 out_dir = vec2(cos(INSTANCE_CUSTOM.x * TAU), sin(INSTANCE_CUSTOM.x * TAU));
	vec2 side = vec2(-out_dir.y, out_dir.x);
	up = VERTEX.y;
	shade = NORMAL.x;
	float slim = 1.0 - 0.5 * p;
	// La langue penche de plus en plus vers l'extérieur.
	float away = INSTANCE_CUSTOM.w + spread * (1.0 - (1.0 - p) * (1.0 - p)) + up * up * high * 0.45;
	vec3 wp = MODEL_MATRIX[3].xyz;
	wp.xz += out_dir * (away + VERTEX.z * slim) + side * VERTEX.x * slim;
	wp.y += swell_at(wp.xz) + up * high - 0.03;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
	if (p <= 0.0 || p >= 1.0) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);   // pas encore née, ou déjà retombée
	}
}

void fragment() {
	vec3 col = up > 0.62 ? foam_col : up > 0.3 ? mid_col : low_col;
	ALBEDO = col * (shade > 0.0 ? vec3(1.0) : vec3(0.86, 0.95, 1.0)) * (day_tint.rgb + MOONLIT * night_amount);
}
