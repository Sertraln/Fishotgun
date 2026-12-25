// Gerbe d'une éclaboussure : dessin 2D animé, toujours face à la caméra (planche de 5 x 2 images).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"
#include "res://shaders/splash_sheet.gdshaderinc"
// Avancée vers la caméra (m) : la gerbe passe devant le lapin et l'eau ne la coupe pas.
uniform float ahead = 1.4;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	at.y += swell_at(at.xz);
	vec3 view = (VIEW_MATRIX * vec4(curve_world(at, INV_VIEW_MATRIX), 1.0)).xyz;
	// Le nœud peut être étiré.
	view.xy += VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	// Seule la profondeur avance : la taille à l'écran ne change pas.
	vec4 near = PROJECTION_MATRIX * vec4(view + vec3(0.0, 0.0, min(ahead, -view.z * 0.5)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;
}

void fragment() {
	vec4 ink = drawing(UV);
	if (ink.a < 0.5) {
		discard;
	}
	ALBEDO = ink.rgb * splash_light();
}
