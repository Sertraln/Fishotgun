// L'air de chaque zone, vu de partout (scripts/airs.gd) : la brume dorée de la Ruche, la cendre du volcan, le sable du
// Désert, la fumée de la Mine. Une feuille devant chaque caméra : pour chaque pixel, on suit le regard jusqu'au décor, et
// l'on ramasse l'air des zones traversées. De loin, chaque zone a donc déjà sa couleur, dans le ciel aussi.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
// La carte de l'air : couleur fois épaisseur, épaisseur. Un pixel couvre une vingtaine de mètres.
uniform sampler2D air : filter_linear, repeat_disable;
// Coin de la carte et sa taille, en mètres.
uniform vec4 land;
uniform float shown = 1.0;

const int STEPS = 9;
// Jusqu'où l'on regarde, et la hauteur au-dessus de l'œil où l'air se vide.
const float FAR = 340.0;
const float TALL = 30.0;
// Vu du dehors, la couleur reste au ras de l'horizon : le ciel du village est bleu.
const float LOW = 13.0;

void vertex() {
	// Le reflet du lac miroir a sa propre profondeur : pas de brume dedans.
	POSITION = vec4(VERTEX.xy, 1.0, in_mirror(INV_VIEW_MATRIX) ? 0.0 : 1.0);
}

void fragment() {
	float z = texelFetch(depth, ivec2(SCREEN_UV * vec2(textureSize(depth, 0))), 0).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, max(z, 0.00001)) * 2.0 - 1.0, 1.0);
	vec3 way = mat3(INV_VIEW_MATRIX) * (seen.xyz / seen.w);
	float span = length(way);
	way /= span;
	// Le ciel n'a pas de fin.
	span = z > 0.00001 ? min(span, FAR) : FAR;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	// Vu du dehors, l'air d'une zone est plus épais : on doit la reconnaître de loin. Dedans, on y voit clair.
	float inside = clamp(textureLod(air, (eye.xz - land.xy) / land.zw, 0.0).a / 0.0015, 0.0, 1.0);
	float dense = mix(2.6, 1.0, inside);
	float tall = mix(LOW, TALL, inside);
	vec3 sum = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < STEPS; i++) {
		// Des pas courts tout près, longs au loin.
		float u = (float(i) + 0.5) / float(STEPS);
		float t = span * u * u;
		vec4 here = textureLod(air, (eye.xz + way.xz * t - land.xy) / land.zw, 0.0);
		float thick = dense * here.a * 2.0 * u * span / float(STEPS) * exp(-max(way.y * t, 0.0) / tall);
		float kept = exp(-thick);
		sum += here.rgb / max(here.a, 0.00001) * (1.0 - kept) * left;
		left *= kept;
	}
	float veil = 1.0 - left;
	ALBEDO = sum / max(veil, 0.0001) * day_tint.rgb;
	ALPHA = veil * shown;
}
