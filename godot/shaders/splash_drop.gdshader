// Gouttes d'une éclaboussure : carrés francs qui volent en cloche et disparaissent dans l'eau.
// Une instance = une goutte. INSTANCE_CUSTOM : xyz = vitesse de départ (m/s), w = côté (m).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
global uniform vec4 day_tint;
global uniform float night_amount;
const float MOONLIT = 0.22;   // la nuit, l'écume reste plus claire que l'eau
// Secondes depuis l'impact, menées par le script.
uniform float age = 0.0;
uniform float gravity = 13.0;
uniform vec3 body_col = vec3(0.560, 0.800, 0.900);
uniform vec3 foam_col = vec3(0.880, 0.955, 0.930);

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * age;
	at.y -= gravity * 0.5 * age * age;
	float side = at.y < MODEL_MATRIX[3].y - 0.1 ? 0.0 : INSTANCE_CUSTOM.w;
	at.y += swell_at(at.xz);
	at += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * side;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(at, INV_VIEW_MATRIX), 1.0);
}

void fragment() {
	// Reflet en haut, eau en dessous.
	ALBEDO = (UV.y < 0.55 ? foam_col : body_col) * (day_tint.rgb + MOONLIT * night_amount);
}
