// Bouffées de fumée et de vapeur en gros pixels, animées dans le shader (une instance = une bouffée).
// INSTANCE_CUSTOM : x = graine, y = taille.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform float period = 4.0;
uniform float rise = 2.5;
uniform float drift = 0.6;
uniform vec2 wind = vec2(0.0);
uniform vec2 sizes = vec2(0.5, 1.6);
uniform vec4 young : source_color = vec4(1.0);
uniform vec4 old : source_color = vec4(1.0);
// Part de la bouffée éclairée par la lave, au départ.
uniform float ember = 0.0;
// De 0 à 1 : bouffée unique menée par le script (poussière). Négatif = en boucle.
uniform float age = -1.0;
varying float life;
varying float seed;
// Tout près de l'œil, une bouffée n'est plus qu'un pavé : elle s'efface.
varying float clear;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	life = age >= 0.0 ? age : fract(TIME / period * (0.8 + 0.4 * fract(seed * 7.3)) + seed);
	float a = seed * 61.0;
	vec3 o = vec3(cos(a), 0.0, sin(a)) * drift * (0.3 + life);
	o.xz += wind * life * life;
	o.y = rise * (1.0 - (1.0 - life) * (1.0 - life) * 0.4 - 0.6 * (1.0 - life));
	float size = mix(sizes.x, sizes.y, sqrt(life)) * INSTANCE_CUSTOM.y;
	vec3 at = MODEL_MATRIX[3].xyz + o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	clear = smoothstep(1.4, 4.6, distance(at, CAMERA_POSITION_WORLD) / size);
	POSITION = curved_position(at, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 q = (floor(UV * 32.0) + 0.5) / 32.0 - 0.5;
	// Des lobes de toutes tailles : un petit nuage plutôt qu'un disque.
	float a = seed * 40.0;
	float d = length(q * 2.0) - 0.52;
	for (int i = 0; i < 5; i++) {
		float r = 0.13 + 0.08 * fract(seed * 17.0 + float(i) * 0.618);
		vec2 c = vec2(cos(a + float(i) * 1.257), sin(a + float(i) * 1.257)) * (0.48 - r);
		d = min(d, (length(q - c) - r) * 2.0);
	}
	if (d > 0.0) {
		discard;
	}
	vec4 c = mix(young, old, life);
	float lit = q.y < -0.1 ? 1.12 : q.y > 0.16 ? 0.84 : 1.0;
	ALBEDO = c.rgb * lit * day_tint.rgb + vec3(0.9, 0.3, 0.08) * ember * (1.0 - smoothstep(0.0, 0.22, life)) * step(0.0, q.y);
	// Le bord est plus mince que le ventre.
	ALPHA = (d > -0.12 ? 0.55 : 1.0) * c.a * clear * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.55, 1.0, life));
}
