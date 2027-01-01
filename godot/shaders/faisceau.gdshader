// Le faisceau de la clé du phare : un cône de lumière qui s'efface au loin, avec un peu de neige qui passe dedans.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_add;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float strength = 0.55;
varying vec3 at;

void vertex() {
	at = VERTEX;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	// UV.y : 0 à la lampe, 1 au bout. De profil, il est plus doux.
	float far = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float k = floor(far * far * 6.0 + 0.5) / 6.0 * smoothstep(0.05, 0.75, side);
	vec3 p = floor((at + vec3(0.0, 0.0, TIME * 0.12)) * 26.0);
	float fleck = step(0.985, bruit_hash(p));
	ALBEDO = tint.rgb * strength * k * (1.0 + fleck * 2.5);
}
