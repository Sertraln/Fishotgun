// Le contour de dessin animé (line.gdshader), et le même, troué là où il cache un lapin (line_voile.gdshader).
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/flutter.gdshaderinc"
#ifdef VOILE
#include "res://shaders/dither.gdshaderinc"
#include "res://shaders/voile.gdshaderinc"
#endif
global uniform vec4 day_tint;
// Réglage « Contours noirs » : 1 = tracés, 0 = masqués.
global uniform float outlines;
// Le monde est calculé à un pixel par gros pixel (DSScreen.thrift) : le trait garde sa largeur à l'écran.
global uniform float ds_block;
uniform float width = 2.4;
uniform vec3 ink = vec3(0.028, 0.10, 0.17);
// Recul du trait en mètres : au-delà du relief du modèle, seule la silhouette est cernée.
uniform float sink = 0.0;
void vertex() {
	if (flutter > 0.0) {
		VERTEX = fluttered(VERTEX, COLOR.a, TIME);
	}
	vec3 wp = curve_world((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX);
	vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	vec3 normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	// L'axe vertical de la projection est retourné selon la cible de rendu.
	vec2 dir = normal.xy / max(length(normal.xy), 0.001) * vec2(1.0, sign(PROJECTION_MATRIX[1][1]));
	float big = (CAMERA_VISIBLE_LAYERS >> 19u & 1u) == 1u ? ds_block : 1.0;
	p.xy += dir * width * 2.0 * min(p.w, 14.0) / (VIEWPORT_SIZE * big);
	p.z -= 0.00015;
	if (sink > 0.0) {
		vec4 far = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0) - vec4(0.0, 0.0, sink, 0.0));
		p.z = far.z / far.w * p.w;
	}
	if (in_mirror(INV_VIEW_MATRIX)) {
		// Le même recul, mesuré dans la profondeur du miroir.
		p.z = mirror_depth(p.w + sink, wp.y - INV_VIEW_MATRIX[2].y * sink) / (p.w + sink) * p.w - 0.00015;
	}
	// Masqué : tous les sommets au même point hors champ, rien n'est dessiné.
	POSITION = outlines > 0.5 ? p : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
#ifdef VOILE
	if (veiled(VERTEX, VIEW_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
#endif
	ALBEDO = ink * day_tint.rgb * day_tint.rgb;
}
