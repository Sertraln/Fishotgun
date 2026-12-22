// Écume d'une éclaboussure, dessin 2D posé à plat sur l'eau (planche de 4 x 2 images).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
#include "res://shaders/splash_sheet.gdshaderinc"

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.y += swell_at(wp.xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
}

void fragment() {
	vec4 ink = drawing(UV);
	if (ink.a < 0.5) {
		discard;
	}
	ALBEDO = ink.rgb * splash_light();
}
